# shellcheck shell=bash
#
#   Copyright (c) 2015-2017 Nat! - Mulle kybernetiK
#   All rights reserved.
#
#   Redistribution and use in source and binary forms, with or without
#   modification, are permitted provided that the following conditions are met:
#
#   Redistributions of source code must retain the above copyright notice, this
#   list of conditions and the following disclaimer.
#
#   Redistributions in binary form must reproduce the above copyright notice,
#   this list of conditions and the following disclaimer in the documentation
#   and/or other materials provided with the distribution.
#
#   Neither the name of Mulle kybernetiK nor the names of its contributors
#   may be used to endorse or promote products derived from this software
#   without specific prior written permission.
#
#   THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
#   AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
#   IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
#   ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE
#   LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
#   CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
#   SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
#   INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
#   CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
#   ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
#
MULLE_FETCH_OPERATION_SH="included"


fetch::operation::usage()
{
   [ "$#" -ne 0 ] && log_error "$1"

   cat <<EOF >&2
Usage:
   ${MULLE_USAGE_NAME} operation [option] <command>

   Currently the only command is "list".

Options:
   -s <scm>  : specify SCM to query operations off

EOF

   exit 1
}


fetch::operation::log_action()
{
   local action="$1" ; shift

   local unused="$1"
   local name="$2"            # name of the clone
   local url="$3"             # URL of the clone
   local branch="$4"          # branch of the clone
   local tag="$5"             # tag to checkout of the clone
   local sourcetype="$6"      # source to use for this clone
   local sourceoptions="$7"   # options to use on source
   local dstdir="$8"          # dstdir of this clone (absolute or relative to $PWD)

   local proposition
   local info

   info=" "

   case "${action}" in
      fetch)
         [ -z "${url}" ]    && _internal_fail "parameter: url is empty"
         [ -z "${dstdir}" ] && _internal_fail "parameter: dstdir is empty"

         proposition=" into "
         if [ -L "${url}" ]
         then
            info=" symlinked "
         fi
      ;;

      search-local|guess|exists)
         [ -z "${url}" ]      && _internal_fail "parameter: url is empty"
         info=" of "
         proposition=" at "
      ;;

      *)
         [ -z "${dstdir}" ]   && _internal_fail "parameter: dstdir is empty"
         [ ! -d "${dstdir}" ] && fail "Directory ${C_RESET_BOLD}${dstdir}${C_ERROR_TEXT} does not exist"
         proposition=" in "
      ;;
   esac

   log_fluff "Perform ${action}${info}${url}${proposition}${dstdir} ..."
}


#
###
#
fetch::operation::can_copy_it()
{
   log_entry "fetch::operation::can_copy_it" "$@"

   local directory="$1"

   directory="${directory#file://}"

   #
   # DEFAULT is no
   #
   if [ "${OPTION_SYMLINK}" != 'COPY' ]
   then
      _log_verbose "Not allowed to copy it. (Use --copy to allow).
Within mulle-sde:
${C_RESET_BOLD}  mulle-sde env set MULLE_SOURCETREE_SYMLINK COPY
"
      return 1
   fi

   if [ ! -d "${directory}" ]
   then
      log_verbose "\"${directory#"${MULLE_USER_PWD}/"}\" is not a directory, can not copy"
      return 1
   fi

   if [ -e "${directory}/.mulle/etc/fetch/no-copy" ]
   then
      log_verbose "Copying disabled by \"${directory#"${MULLE_USER_PWD}/"}/.mulle/etc/fetch/no-copy\""
      return 1
   fi

   #
   # lazy load this as we need it now
   #
   if [ -z "${MULLE_FETCH_GIT_SH}" ]
   then
      # shellcheck source=src/mulle-fetch-git.sh
      . "${MULLE_FETCH_LIBEXEC_DIR}/mulle-fetch-git.sh" || exit 1
   fi

   if fetch::git::is_repository "${directory}"
   then
       # if bare repo, we can only clone anyway
      if fetch::git::is_bare_repository "${directory}"
      then
         log_verbose "${directory#"${MULLE_USER_PWD}/"} is a bare git repository. So no copying"
         return 1
      fi
   else
      log_info "${directory#"${MULLE_USER_PWD}/"} is not a git repository. Can only copy or symlink."
   fi

   log_debug "Copy of local directory \"${directory#"${MULLE_USER_PWD}/"}\" is possible"
   return 0
}


#
###
#
fetch::operation::can_symlink_it()
{
   log_entry "fetch::operation::can_symlink_it" "$@"

   local directory="$1"

   directory="${directory#file://}"

   [ "${OPTION_SYMLINK}" = 'COPY' ] && _internal_fail "should not have come here"

   #
   # DEFAULT is no
   #
   if [ "${OPTION_SYMLINK}" != 'YES' ]
   then
      _log_verbose "Not allowed to symlink it. (Use --symlink to allow).
Within mulle-sde:
${C_RESET_BOLD}  mulle-sde env set MULLE_SOURCETREE_SYMLINK YES
"
      return 1
   fi

   case "${MULLE_UNAME}" in
      minwgw)
         _log_verbose "Can't symlink it, because symlinking is unavailable on \
this platform"
         return 1
      ;;
   esac

   if [ ! -d "${directory}" ]
   then
      log_verbose "\"${directory#"${MULLE_USER_PWD}/"}\" is not a directory, can not symlink"
      return 1
   fi

   if [ -e "${directory}/.mulle/etc/fetch/no-symlink" ]
   then
      log_verbose "Symlinking disabled by \"${directory#"${MULLE_USER_PWD}/"}/.mulle/etc/fetch/no-symlink\""
      return 1
   fi

   #
   # lazy load this as we need it now
   #
   if [ -z "${MULLE_FETCH_GIT_SH}" ]
   then
      # shellcheck source=src/mulle-fetch-git.sh
      . "${MULLE_FETCH_LIBEXEC_DIR}/mulle-fetch-git.sh" || exit 1
   fi

   if fetch::git::is_repository "${directory}"
   then
       # if bare repo, we can only clone anyway
      if fetch::git::is_bare_repository "${directory}"
      then
         log_verbose "${directory#"${MULLE_USER_PWD}/"} is a bare git repository. So no symlinking"
         return 1
      fi
   else
      log_info "${directory#"${MULLE_USER_PWD}/"} is not a git repository. Can only copy or symlink."
   fi

   log_debug "Symlink to local directory \"${directory#"${MULLE_USER_PWD}/"}\" is possible"

   return 0
}



fetch::operation::r_type_of_local_item()
{
   log_entry "fetch::operation::r_type_of_local_item" "$@"

   local url="$1"
   local sourcetype="$2"

   case "${url}" in
      *.tar|*.tgz|*.tar.gz)
         log_debug "tar"
         RVAL="tar"
         return
      ;;

      *.zip)
         log_debug "zip"
         RVAL="zip"
         return
      ;;
   esac

   case "${sourcetype}" in
      'clib')
         if [ -f "${url}/clib.json" ]
         then
            log_debug "clib"
            RVAL="clib"
            return
         fi
      ;;

      'svn')
         if [ -d "${url}/.svn" ]
         then
            log_debug "svn"
            RVAL="svn"
            return
         fi
      ;;

      *)
         if [ -d "${url}/.git" ]
         then
            log_debug "git"
            RVAL="git"
            return
         fi
      ;;
   esac

   RVAL=
   return 1
}


fetch::operation::get_local_item()
{
   log_entry "fetch::operation::get_local_item" "$@"

   local unused="$1"
   local name="$2"            # name of the clone
   local url="$3"             # URL of the clone
   local branch="$4"          # branch of the clone
   local tag="$5"             # tag to checkout of the clone
   local sourcetype="$6"      # source to use for this clone
   local sourceoptions="$7"   # options to use on source
   local dstdir="$8"          # dstdir of this clone (absolute or relative to $PWD)

   if [ -z "${MULLE_FETCH_SEARCH_PATH}" ]
   then
      _log_fluff "Not searching local filesystem because MULLE_FETCH_SEARCH_PATH \
is empty (use --local-search-path to set)"
      return
   fi

   local operation

   fetch::source::r_get_plugin_function "${sourcetype}" "search-local"
   operation="${RVAL}"

   if [ -z "${operation}" ]
   then
      _log_fluff "Not searching locals because source \"${sourcetype}\" does \
not support \"${operation}\""
      return 1
   fi

   exekutor "${operation}" "$@"
}


fetch::operation::r_modify_sourcetype()
{
   log_entry "fetch::operation::r_modify_sourcetype" "$@"

   local sourcetype="$1"      # source to use for this clone
   local sourceoptions="$2"   # options to use on source
   local dstdir="$3"          # dstdir of this clone (absolute or relative to $PWD)

   case "${sourcetype}" in
      'symlink')
         # windows can actually symlink, so check if it does
         case "${MULLE_UNAME}" in
            'mingw'|'msys'|'windows')
               sourcetype='copy'  # pessimist

               local testdir

               # create a directory besides dstdir
               r_dirname "${dstdir}"
               testdir="${RVAL}"

               local symlink

               r_uuidgen
               symlink="${testdir}/${RVAL}"

               if ln -s "${testdir}" "${symlink}" 2> /dev/null
               then
                  rm "${symlink}"
                  sourcetype='symlink'
               fi
            ;;
         esac
      ;;
   esac


   RVAL="${sourcetype}"
}


# MEMO: github cannot do "git archive"
fetch::operation::_operation()
{
   log_entry "fetch::operation::_operation" "$@"

   local unused="$1"
   local name="$2"            # name of the clone
   local url="$3"             # URL of the clone
   local branch="$4"          # branch of the clone
   local tag="$5"             # tag to checkout of the clone
   local sourcetype="$6"      # source to use for this clone
   local sourceoptions="$7"   # options to use on source
   local dstdir="$8"          # dstdir of this clone (absolute or relative to $PWD)

   [ $# -eq 8 ]           || _internal_fail "parameters imcomplete"
   [ ! -z "${ROOT_DIR}" ] || _internal_fail "ROOT_DIR should not be empty"

   case "${dstdir}" in
      file:*)
         dstdir="${dstdir#file:}"
         dstdir="${dstdir#//}"
         ;;

      *://*)
         fail "Destination \"${dstdir}\" must be on local filesystem"
      ;;
   esac

   local found
   local rc
   local localtype
   local proposed_sourcetype
   local clibmode

   if [ "${sourcetype}" = 'clib' ]
   then
      clibmode="`fetch::source::get_option "${sourceoptions}" "clibmode"`"
      clibmode="${clibmode:-${MULLE_FETCH_CLIB_MODE:-}}"
   fi

   log_setting "sourcetype: ${sourcetype}"

   case "${url}" in
      #
      # don't move up using url
      #
      *'/../'*|'../'*|*'/..'|'..')
         case "${sourcetype}" in
            'symlink'|'copy'|'clib')
            ;;

            *)
               _internal_fail "Faulty url \"${url}\" should have been caught before"
            ;;
         esac
      ;;

      '/'*|file:*)
         if [ "${OPTION_SYMLINK}" = 'COPY' ] && fetch::operation::can_copy_it "${url}"
         then
            proposed_sourcetype='copy'
         else
            if [ "${OPTION_SYMLINK}" != 'NO' ] && fetch::operation::can_symlink_it "${url}"
            then
               proposed_sourcetype='symlink'
            fi
         fi
      ;;

      *)
         found=''
         if [ "${sourcetype}" = 'clib' -a "${clibmode}" = 'deep-copy' ]
         then
            log_fluff "Skipping local clib search for deep-copy"
         else
            found="`fetch::operation::get_local_item "$@"`"
         fi
         if [ ! -z "${found}" ]
         then
            log_debug "local item found: ${found}"

            # will tell us if this is a git repos, svn repo
            # or an archive
            fetch::operation::r_type_of_local_item "${found}" "${sourcetype}"
            localtype="${RVAL}"

            log_setting "localtype : ${localtype}"

            case "${localtype}" in
               ''|'clib')
                  if [ "${OPTION_SYMLINK}" = 'COPY' ] && fetch::operation::can_copy_it "${found}"
                  then
                     r_symlink_relpath "${found}" "${ROOT_DIR}"
                     url="${RVAL}"
                     proposed_sourcetype='copy'
                  else
                     if [ "${OPTION_SYMLINK}" != 'NO' ] && fetch::operation::can_symlink_it "${found}"
                     then
                        r_symlink_relpath "${found}" "${ROOT_DIR}"
                        url="${RVAL}"
                        proposed_sourcetype='symlink'
                     fi
                  fi
               ;;

               git|svn)
                  log_fluff "Found local ${localtype} item \"${found}\""
                  url="${found}"
                  sourcetype="${localtype}"

                  if [ "${OPTION_SYMLINK}" = 'COPY' ] && fetch::operation::can_copy_it "${found}"
                  then
                     sourcetype='copy'
                     r_symlink_relpath "${found}" "${ROOT_DIR}"
                     url="${RVAL}"

                     log_fluff "Using copy of local item \"${url}\""
                  else
                     if [ "${OPTION_SYMLINK}" != 'NO' ] && fetch::operation::can_symlink_it "${found}"
                     then
                        sourcetype='symlink'
                        r_symlink_relpath "${found}" "${ROOT_DIR}"
                        url="${RVAL}"

                        log_fluff "Using symlink to local item \"${url}\""
                     fi
                  fi
               ;;

               tar|zip)
                  log_fluff "Found local ${localtype} item \"${found}\""
                  if [ "${sourcetype}" = "${localtype}" ]
                  then
                     r_symlink_relpath "${found}" "${ROOT_DIR}"
                     url="${RVAL}"
                  fi
               ;;
            esac
         else
            log_debug "no local item found"
         fi
      ;;
   esac

   log_setting "sourcetype   : ${sourcetype}"
   log_setting "proposed     : ${proposed_sourcetype}"

   if [ ! -z "${proposed_sourcetype}" -a "${proposed_sourcetype}" != "${sourcetype}" ]
   then
      case "${sourcetype}" in
         'git'|'svn'|'symlink'|'copy'|'tar'|'zip')
            log_debug "Change ${sourcetype} to "${proposed_sourcetype}
            sourcetype="${proposed_sourcetype}"
         ;;

         'clib')
            include "array"

            r_assoc_array_set "${sourceoptions}" "cliblocal" 'YES'
            sourceoptions="${RVAL//$'\n'/,}"
         ;;
      esac
   fi

   log_setting "sourcetype   : ${sourcetype}"
   log_setting "sourceoptions: ${sourceoptions}"

   #
   # change 'symlink' to 'copy' depending on platform or other circumstances
   #
   fetch::operation::r_modify_sourcetype "${sourcetype}" \
                                         "${sourceoptions}" \
                                         "${dstdir}"
   sourcetype="${RVAL}"

   log_setting "sourcetype: ${sourcetype}"
   log_setting "url:        ${url}"

   fetch::source::operation "fetch" \
                            "${unused}" \
                            "${name}" \
                            "${url}" \
                            "${branch}" \
                            "${tag}" \
                            "${sourcetype}" \
                            "${sourceoptions}" \
                            "${dstdir}"

   rc="$?"
   case $rc in
      0)
      ;;

      111)
         fail "Source \"${sourcetype}\" is unknown"
      ;;

      *)
         rmdir_safer "${dstdir}"  # remove partial or wrong clone/unpack
         return $rc
      ;;
   esac

   if [ "${sourcetype}" = 'symlink' -a "${OPTION_SYMLINK_RETURNS_4}" = 'YES' ]
   then
      return 4
   fi

   return 0
}


fetch::operation::do()
{
   log_entry "fetch::operation::do" "$@"

   local opname="$1" ; shift

   [ -z "${opname}" ] && _internal_fail "operation is empty"

   fetch::operation::log_action "${opname}" "$@"

#   local unused="$1"
   local name="$2"             # name of the clone
#   local url="$3"             # URL of the clone
#   local branch="$4"          # branch of the clone
#   local tag="$5"              # tag to checkout of the clone
   local sourcetype="$6"       # source to use for this clone
#   local sourceoptions="$7"   # options to use on source
#   local dstdir="$8"          # dstdir of this clone (absolute or relative to $PWD)

   [ -z "${sourcetype}" ] && _internal_fail "source is empty"

   local rc

   case "${opname}" in
      'fetch')
         fetch::operation::_operation "$@"
         rc=$?

         log_debug "fetch::operation::do \"${opname}\": \"${sourcetype}\" returns with ${rc}"

         return "${rc}"
      ;;
   esac

   fetch::source::operation "${opname}" "$@"
   rc=$?

   case $rc in
      0)
      ;;

      111)
         log_error "\"${sourcetype}\" does not support \"${opname}\""
      ;;

      *)
         case "${opname}" in
            'search-local'|'exists')
               log_fluff "\"${sourcetype}\": ${opname} failed for \"${name:-${url}}\""
            ;;

            *)
               log_error "\"${sourcetype}\": ${opname} failed for \"${name:-${url}}\""
            ;;
         esac
      ;;
   esac

   log_debug "fetch::operation::do \"${opname}\": \"${sourcetype}\" returns with ${rc}"
   return "${rc}"
}


fetch::operation::_list()
{
   log_entry "fetch::operation::_list" "$@"

   local sourcetype="$1"
   local operations="$2"

   local opname
   local operation
   local funcname

   .foreachline opname in ${operations}
   .do
      funcname="${opname//-/_}"
      operation="fetch::plugin::${sourcetype}::${funcname}_project"
      if shell_is_function "${operation}"
      then
         printf "%s\n" "${opname}"
      fi
   .done
}


fetch::operation::list()
{
   log_entry "fetch::operation::list" "$@"

   log_info "Operations"

   fetch::operation::_list "$1" "\
checkout
fetch
search-local
set-url
status
update
upgrade"
}



fetch::commands::operation_main()
{
   log_entry "fetch::commands::operation_main" "$@"

   local OPTION_SCM="git"

   while [ $# -ne 0 ]
   do
      case "$1" in
         -h*|--help|help)
            fetch::operation::usage
         ;;

         -s|--source|--scm)
            [ $# -eq 1 ] && fail "Missing argument to \"$1\""
            shift

            OPTION_SCM="$1"
         ;;

         -*)
            fetch::operation::usage "Unknown option \"$1\""
         ;;

         *)
            break
         ;;
      esac

      shift
   done

   [ $# -eq 0 ] && fetch::operation::usage

   local cmd="$1"
   shift

   case "${cmd}" in
      list)
         [ $# -ne 0 ] && fetch::operation::usage "superfluous parameters"

         # shellcheck source=mulle-fetch-plugin.sh
         . "${MULLE_FETCH_LIBEXEC_DIR}/mulle-fetch-plugin.sh" || \
            fail "failed to load ${MULLE_FETCH_LIBEXEC_DIR}/mulle-fetch-plugin.sh"

         fetch::plugin::load_all "scm"
         fetch::operation::list "${OPTION_SCM}" "scm"
      ;;

      "")
         fetch::operation::usage
      ;;

      *)
         fetch::operation::usage "Unknown command \"$1\""
      ;;
   esac
}
