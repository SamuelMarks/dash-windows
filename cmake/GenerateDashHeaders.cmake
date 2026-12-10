#[=======================================================================[.rst:
GenerateDashHeaders
-------------------

Out-of-tree bootstrap and code-generation module for ``dash-windows``.

This module populates ``${CMAKE_BINARY_DIR}/dash_generated`` and compiles
DASH's native host bootstrap generators inside
``${CMAKE_BINARY_DIR}/dash_host_tools`` without writing any files into or
applying any patches to the upstream ``${DASH_SOURCE_DIR}`` checkout.

Generated Headers and Translation Units
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

All generated files are emitted strictly under ``GENERATED_DIR``
(default ``${CMAKE_BINARY_DIR}/dash_generated``):

* ``config.h`` — Cross-platform configuration header tailored for Windows/MSVC
  (backed by ``auto-win-msvc``) and POSIX hosts (macOS, Linux, BSD).
* ``builtins.def``, ``builtins.h``, ``builtins.c`` — Generated out-of-tree from
  ``${DASH_SOURCE_DIR}/src/builtins.def.in`` (CMake equivalent of ``mkbuiltins``).
* ``token.h``, ``token_vars.h`` — Generated out-of-tree from
  ``${DASH_SOURCE_DIR}/src/mktokens`` (CMake equivalent of ``mktokens``).
* ``nodes.h``, ``nodes.c`` — Generated out-of-tree by the host-compiled
  ``mknodes`` binary from ``nodetypes`` and ``nodes.c.pat``.
* ``syntax.h``, ``syntax.c`` — Generated out-of-tree by the host-compiled
  ``mksyntax`` binary.
* ``signames.c`` — Generated out-of-tree by the host-compiled ``mksignames``
  binary using target-accurate ``NSIG`` and ``SIG*`` definitions.
* ``init.c`` — Generated out-of-tree by the host-compiled ``mkinit`` binary
  with working directory ``GENERATED_DIR`` over pristine ``${DASH_SOURCE_DIR}/src/*.c``.

Functions
^^^^^^^^^

.. command:: dash_windows_generate_headers

  Generates ``config.h`` and all DASH bootstrap tables/sources out-of-tree::

    dash_windows_generate_headers(
        DASH_SOURCE_DIR <path>
        GENERATED_DIR <path>
        HOST_TOOLS_DIR <path>
        CORE_SOURCES <src1> [<src2> ...]
        [CDD_C_TRANSFORM <filepath>]
        [POSIX_INCLUDES_DIR <path>]
        OUT_GENERATED_SOURCES <var>
        OUT_GENERATED_HEADERS <var>
    )
#]=======================================================================]

include_guard(GLOBAL)

# Internal helper: writes `_content` to `_filepath` only when missing or changed
# so unchanged re-configures preserve timestamps.
function(_dash_windows_write_if_changed _filepath _content)
    get_filename_component(_parent_dir "${_filepath}" DIRECTORY)
    file(MAKE_DIRECTORY "${_parent_dir}")
    if(EXISTS "${_filepath}")
        file(READ "${_filepath}" _existing)
        if("${_existing}" STREQUAL "${_content}")
            return()
        endif()
    endif()
    file(WRITE "${_filepath}" "${_content}")
endfunction()

# Internal helper: generates `${_gen_dir}/config.h` tailored for Windows/MSVC
# (`auto-win-msvc`) and POSIX hosts without touching `${DASH_SOURCE_DIR}`.
function(_dash_windows_generate_config_h _gen_dir)
    set(_cfg "/*
 * Automatically generated out-of-tree by cmake/GenerateDashHeaders.cmake.
 * Upstream DASH checkout remains 100% unmodified.
 */
#ifndef DASH_WINDOWS_GENERATED_CONFIG_H
#define DASH_WINDOWS_GENERATED_CONFIG_H

#ifndef HAVE_CONFIG_H
#define HAVE_CONFIG_H 1
#endif

#ifndef _GNU_SOURCE
#define _GNU_SOURCE 1
#endif

#ifndef _DEFAULT_SOURCE
#define _DEFAULT_SOURCE 1
#endif

#if !defined(_WIN32) && !defined(_MSC_VER)
#ifndef _DARWIN_C_SOURCE
#define _DARWIN_C_SOURCE 1
#endif
#ifndef _POSIX_C_SOURCE
#define _POSIX_C_SOURCE 200809L
#endif
#endif

#ifndef BSD
#define BSD 1
#endif

#ifndef SHELL
#define SHELL 1
#endif

#ifndef SMALL
#define SMALL 1
#endif

#ifndef WITH_LINENO
#define WITH_LINENO 1
#endif

#ifndef IFS_BROKEN
#define IFS_BROKEN 1
#endif

#if defined(__DOS__) || defined(__MSDOS__)
#ifndef JOBS
#define JOBS 0
#endif
#else
#ifndef JOBS
#define JOBS 1
#endif
#endif

#define HAVE_ALLOCA_H 1
#define HAVE_PATHS_H 1
#define HAVE_SYS_WAIT_H 1
#define HAVE_BSEARCH 1
#define HAVE_FACCESSAT 1
#define HAVE_GETPWNAM 1
#define HAVE_GETRLIMIT 1
#define HAVE_ISALPHA 1
#define HAVE_KILLPG 1
#define HAVE_MEMFD_CREATE 1
#define HAVE_MEMRCHR 1
#define HAVE_MEMPCPY 1
#define HAVE_SIGSETMASK 1
#define HAVE_STPCPY 1
#define HAVE_STRCHRNUL 1
#define HAVE_STRSIGNAL 1
#define HAVE_STRTOD 1
#define HAVE_STRTOIMAX 1
#define HAVE_STRTOUMAX 1
#define HAVE_SYSCONF 1
#define HAVE_WAIT3 1
#define HAVE_DECL_ISBLANK 1

#if defined(_WIN32) || defined(_MSC_VER) || defined(__DOS__) || defined(__MSDOS__)
#define HAVE_F_DUPFD_CLOEXEC 0
#elif defined(__linux__)
#define HAVE_F_DUPFD_CLOEXEC 1
#else
#define HAVE_F_DUPFD_CLOEXEC 1
#endif

#define USE_MEMFD_CREATE 0
#define USE_TEE 0

#if defined(_WIN32) || defined(_MSC_VER)
#ifndef _PATH_BSHELL
#define _PATH_BSHELL \"dash.exe\"
#endif
#ifndef _PATH_DEVNULL
#define _PATH_DEVNULL \"NUL\"
#endif
#ifndef _PATH_TTY
#define _PATH_TTY \"CON\"
#endif
#else
#ifndef _PATH_BSHELL
#define _PATH_BSHELL \"/bin/sh\"
#endif
#ifndef _PATH_DEVNULL
#define _PATH_DEVNULL \"/dev/null\"
#endif
#ifndef _PATH_TTY
#define _PATH_TTY \"/dev/tty\"
#endif
#endif

#ifndef PATH_MAX
#define PATH_MAX 4096
#endif

#define stat64 stat
#define fstat64 fstat
#define lstat64 lstat
#define open64 open
#define readdir64 readdir
#define dirent64 dirent
#define glob64_t glob_t
#define glob64 glob
#define globfree64 globfree

#ifndef DASH_PREPROCESS_BUILTINS_DEF
/*
 * Pre-include <stdio.h>, <stdlib.h>, and <inttypes.h> before DASH headers such
 * as src/bltin/bltin.h redefine FILE/printf/fprintf/fflush/getprogname.
 */
#include <stdio.h>
#include <stdlib.h>
#include <inttypes.h>
#if defined(_WIN32) || defined(_MSC_VER)
#include <unistd.h>
#endif

#if defined(_MSC_VER)
/*
 * Suppress MSVC /W4 stylistic diagnostics inherent to unmodified upstream BSD
 * Almquist shell idioms (unused builtin argc/argv, SHELL_ALIGN anonymous union
 * sizeof, K&R integer narrowing, and system.h uninitialized_var(x) self-init).
 */
#pragma warning(disable: 4005 4018 4100 4116 4127 4244 4245 4267 4389 4456 4459 4700 4701 4702)
#endif

#ifndef PRIdMAX
#if defined(_MSC_VER) || defined(_WIN32)
#define PRIdMAX \"lld\"
#else
#define PRIdMAX \"jd\"
#endif
#endif

#include \"posix-strings.h\"

#if (defined(_WIN32) || defined(_MSC_VER)) && !defined(__DOS__) && !defined(__MSDOS__)
#include <setjmp.h>
#include \"posix-core.h\"

#if defined(_MSC_VER) && (defined(_M_X64) || defined(_M_AMD64))
static __inline int _dash_win_clear_jmp_frame(jmp_buf env, int rc)
{
\tif (rc == 0) {
\t\t((unsigned __int64 *)env)[0] = 0;
\t}
\treturn rc;
}
#undef setjmp
#define setjmp(env) _dash_win_clear_jmp_frame((env), _setjmp(env))
#endif

struct job;
union node;
struct jmploc;
struct redirtab;
extern int vforked;
extern int exitstatus;
extern int back_exitstatus;
extern int savestatus;
extern int evalskip;
extern int loopnest;
extern int suppressint;
extern int exception;
extern int trapcnt;
extern int tpip[2];
extern struct jmploc *handler;
extern struct redirtab *redirlist;
extern void unwindredir(struct redirtab *stop);
extern void awm_user_flushall(void);
#if defined(_MSC_VER)
__declspec(noreturn) void exitshell(void);
#else
void exitshell(void) __attribute__((__noreturn__));
#endif

struct _dash_wine_subshell_save {
\tint is_subshell;
\tint in_exitshell;
\tint saved_vforked;
\tint saved_exitstatus;
\tint saved_back_exitstatus;
\tint saved_savestatus;
\tint saved_evalskip;
\tint saved_loopnest;
\tint saved_suppressint;
\tint saved_exception;
\tint saved_trapcnt;
\tint saved_tpip0;
\tint saved_tpip1;
\tstruct jmploc *saved_handler;
\tstruct redirtab *saved_redirlist;
};

extern struct _dash_wine_subshell_save _g_dash_wine_save_slots[18];

static __inline struct _dash_wine_subshell_save *_dash_wine_save_slot(int depth)
{
\tint idx = (depth >= 0 && depth < 18) ? depth : 17;
\treturn &_g_dash_wine_save_slots[idx];
}

static __inline int _dash_has_native_fork(void)
{
\tstatic int cached = -1;
\tif (cached < 0) {
\t\tstruct posix_core_win32_hooks hk;
\t\tvoid *ntdll;
\t\tposix_core_get_default_win32_hooks(&hk);
\t\tntdll = hk.get_module_handle_fn ? hk.get_module_handle_fn(\"ntdll.dll\") : NULL;
\t\tcached = (ntdll && hk.get_proc_address_fn &&
\t\t          hk.get_proc_address_fn(ntdll, \"RtlCloneUserProcess\") != NULL)
\t\t             ? 1
\t\t             : 0;
\t}
\treturn cached;
}

static __inline int _dash_wine_forkshell_push(void)
{
\tint d = awm_vfork_depth();
\tstruct _dash_wine_subshell_save *s;
\tif (awm_vfork_push(NULL) != 0) {
\t\treturn -1;
\t}
\ts = _dash_wine_save_slot(d);
\ts->is_subshell = 1;
\ts->in_exitshell = 0;
\ts->saved_vforked = vforked;
\ts->saved_exitstatus = exitstatus;
\ts->saved_back_exitstatus = back_exitstatus;
\ts->saved_savestatus = savestatus;
\ts->saved_evalskip = evalskip;
\ts->saved_loopnest = loopnest;
\ts->saved_suppressint = suppressint;
\ts->saved_exception = exception;
\ts->saved_trapcnt = trapcnt;
\ts->saved_tpip0 = tpip[0];
\ts->saved_tpip1 = tpip[1];
\ts->saved_handler = handler;
\ts->saved_redirlist = redirlist;
\treturn 0;
}

static __inline int _dash_wine_vfork_push(void)
{
\tint d = awm_vfork_depth();
\tstruct _dash_wine_subshell_save *s;
\tif (awm_vfork_push(NULL) != 0) {
\t\treturn -1;
\t}
\ts = _dash_wine_save_slot(d);
\ts->is_subshell = 0;
\ts->in_exitshell = 0;
\treturn 0;
}

static __inline void _dash_wine_forkshell_child_prep(void)
{
\tvforked = 1;
\tredirlist = NULL;
\tawm_vfork_arm_child_fork();
}

static __inline int _dash_wine_forkshell_parent_restore(
\tstruct job *jp,
\tunion node *n,
\tint mode,
\tint (*real_fn)(struct job *, union node *, int)
)
{
\tint d = awm_vfork_depth();
\tstruct _dash_wine_subshell_save *s = _dash_wine_save_slot(d);
\tvforked = s->saved_vforked;
\texitstatus = s->saved_exitstatus;
\tback_exitstatus = s->saved_back_exitstatus;
\tsavestatus = s->saved_savestatus;
\tevalskip = s->saved_evalskip;
\tloopnest = s->saved_loopnest;
\tsuppressint = s->saved_suppressint;
\texception = s->saved_exception;
\ttrapcnt = s->saved_trapcnt;
\ttpip[0] = s->saved_tpip0;
\ttpip[1] = s->saved_tpip1;
\thandler = s->saved_handler;
\tredirlist = s->saved_redirlist;
\ts->is_subshell = 0;
\ts->in_exitshell = 0;
\tawm_vfork_arm_parent_fork(awm_vfork_parent_pid());
\treturn real_fn(jp, n, mode);
}

static __inline void _dash_wine_exit(int st)
{
\tint d = awm_vfork_depth();
\tif (!_dash_has_native_fork() && d > 0) {
\t\tstruct _dash_wine_subshell_save *s = _dash_wine_save_slot(d - 1);
\t\tif (s->is_subshell) {
\t\t\tif (!s->in_exitshell && trapcnt > s->saved_trapcnt) {
\t\t\t\ts->in_exitshell = 1;
\t\t\t\texitstatus = st;
\t\t\t\tvforked = 0;
\t\t\t\texitshell();
\t\t\t}
\t\t\tunwindredir(NULL);
\t\t\tawm_user_flushall();
\t\t}
\t\tawm_vfork_exit(st);
\t}
\t_exit(st);
}

#undef vfork
#define vfork() \\
\t(_dash_has_native_fork() \\
\t\t? (vfork)() \\
\t\t: (_dash_wine_vfork_push() != 0 \\
\t\t\t? -1 \\
\t\t\t: (setjmp(*(jmp_buf *)awm_vfork_jb()) == 0 \\
\t\t\t\t? 0 \\
\t\t\t\t: awm_vfork_parent_pid())))

#undef _exit
#define _exit(st) _dash_wine_exit(st)

#define _DASH_WINE_FORKSHELL_BRIDGE(jp, n, mode) \\
\t(_dash_has_native_fork() \\
\t\t? (forkshell)((jp), (n), (mode)) \\
\t\t: (_dash_wine_forkshell_push() != 0 \\
\t\t\t? -1 \\
\t\t\t: (setjmp(*(jmp_buf *)awm_vfork_jb()) == 0 \\
\t\t\t\t? (_dash_wine_forkshell_child_prep(), (forkshell)((jp), (n), (mode))) \\
\t\t\t\t: _dash_wine_forkshell_parent_restore((jp), (n), (mode), (forkshell)))))
#endif /* (_WIN32 || _MSC_VER) && !__DOS__ */
#endif /* !DASH_PREPROCESS_BUILTINS_DEF */

#endif /* DASH_WINDOWS_GENERATED_CONFIG_H */
")
    _dash_windows_write_if_changed("${_gen_dir}/config.h" "${_cfg}")
endfunction()

# Internal helper: generates `token.h` and `token_vars.h` in `${_gen_dir}`
# directly from pristine `${_dash_src_dir}/src/mktokens`.
function(_dash_windows_generate_tokens _dash_src_dir _gen_dir)
    set(_mktokens_file "${_dash_src_dir}/src/mktokens")
    if(NOT EXISTS "${_mktokens_file}")
        message(FATAL_ERROR "Missing upstream mktokens at ${_mktokens_file}")
    endif()

    file(READ "${_mktokens_file}" _raw)
    string(REPLACE "\r\n" "\n" _raw "${_raw}")
    string(REPLACE ";" "__DASH_SEMI__" _raw "${_raw}")
    string(REPLACE "\n" ";" _lines "${_raw}")

    set(_in_table FALSE)
    set(_idx 0)
    set(_kwdoffset -1)
    set(_in_kwd FALSE)

    set(_token_h "")
    set(_endlist_body "")
    set(_tokname_body "")
    set(_parsekwd_items "")

    foreach(_line IN LISTS _lines)
        if(NOT _in_table)
            if(_line MATCHES "<<\\\\!")
                set(_in_table TRUE)
            endif()
        else()
            if("${_line}" STREQUAL "!")
                break()
            endif()
            if(_line MATCHES "^([^ \t]+)[ \t]+([01])[ \t]+(.*)$")
                set(_t_macro "${CMAKE_MATCH_1}")
                set(_t_end "${CMAKE_MATCH_2}")
                set(_t_disp "${CMAKE_MATCH_3}")
                string(REPLACE "__DASH_SEMI__" ";" _t_disp "${_t_disp}")

                string(APPEND _token_h "#define ${_t_macro} ${_idx}\n")
                string(APPEND _endlist_body "\t${_t_end},\n")

                string(REPLACE "\"" "\\\"" _t_disp_escaped "${_t_disp}")
                string(APPEND _tokname_body "\t\"${_t_disp_escaped}\",\n")

                if("${_t_macro}" STREQUAL "TNOT")
                    set(_kwdoffset ${_idx})
                    set(_in_kwd TRUE)
                endif()
                if(_in_kwd)
                    string(REPLACE "\"" "" _t_kw "${_t_disp}")
                    string(REPLACE ";" "__DASH_SEMI__" _t_kw_safe "${_t_kw}")
                    list(APPEND _parsekwd_items "${_t_kw_safe}")
                endif()

                math(EXPR _idx "${_idx} + 1")
            endif()
        endif()
    endforeach()

    if(_idx EQUAL 0 OR _kwdoffset LESS 0)
        message(FATAL_ERROR "Failed to parse token table from ${_mktokens_file}")
    endif()

    list(LENGTH _parsekwd_items _kwd_count)
    set(_parsekwd_body "")
    set(_k_i 0)
    foreach(_kw_safe IN LISTS _parsekwd_items)
        math(EXPR _k_next "${_k_i} + 1")
        string(REPLACE "__DASH_SEMI__" ";" _kw "${_kw_safe}")
        if(_k_next LESS _kwd_count)
            string(APPEND _parsekwd_body "\t\"${_kw}\",\n")
        else()
            string(APPEND _parsekwd_body "\t\"${_kw}\"\n")
        endif()
        set(_k_i ${_k_next})
    endforeach()

    set(_token_vars_h "
/* Array indicating which tokens mark the end of a list */
static const char tokendlist[] = {
${_endlist_body}};

static const char *const tokname[] = {
${_tokname_body}};

#define KWDOFFSET ${_kwdoffset}

static const char *const parsekwd[] = {
${_parsekwd_body}};
")

    _dash_windows_write_if_changed("${_gen_dir}/token.h" "${_token_h}")
    _dash_windows_write_if_changed("${_gen_dir}/token_vars.h" "${_token_vars_h}")
endfunction()

# Internal helper: generates `builtins.def`, `builtins.c`, and `builtins.h`
# in `${_gen_dir}` directly from pristine `${_dash_src_dir}/src/builtins.def.in`.
function(_dash_windows_generate_builtins _dash_src_dir _gen_dir)
    set(_def_in "${_dash_src_dir}/src/builtins.def.in")
    if(NOT EXISTS "${_def_in}")
        message(FATAL_ERROR "Missing upstream builtins.def.in at ${_def_in}")
    endif()

    if(CMAKE_SYSTEM_NAME STREQUAL "DOS")
        set(_jobs_enabled FALSE)
    else()
        set(_jobs_enabled TRUE)
    endif()
    set(_small_enabled TRUE)
    set(_getrlimit_enabled TRUE)

    file(READ "${_def_in}" _raw)
    string(REPLACE "\r\n" "\n" _raw "${_raw}")
    # Strip C block comments /* ... */
    string(REGEX REPLACE "/\\*([^*]|\\*+[^*/])*\\*+/" "" _raw "${_raw}")
    string(REPLACE ";" "__DASH_SEMI__" _raw "${_raw}")
    string(REPLACE "[" "__DASH_LBRACK__" _raw "${_raw}")
    string(REPLACE "]" "__DASH_RBRACK__" _raw "${_raw}")
    string(REPLACE "\n" ";" _lines "${_raw}")

    set(_active_stack "1")
    set(_active TRUE)
    set(_builtins_def_text "")
    set(_func_decls "")
    set(_raw_entries "")

    foreach(_line IN LISTS _lines)
        string(STRIP "${_line}" _trimmed)
        if("${_trimmed}" STREQUAL "")
            continue()
        endif()

        if(_trimmed MATCHES "^#[ \t]*ifndef[ \t]+([A-Za-z0-9_]+)")
            set(_sym "${CMAKE_MATCH_1}")
            set(_cond TRUE)
            if("${_sym}" STREQUAL "JOBS")
                set(_cond FALSE)
            elseif("${_sym}" STREQUAL "SMALL" AND _small_enabled)
                set(_cond FALSE)
            elseif("${_sym}" STREQUAL "HAVE_GETRLIMIT" AND _getrlimit_enabled)
                set(_cond FALSE)
            endif()
            if(_active AND _cond)
                list(APPEND _active_stack "1")
            else()
                list(APPEND _active_stack "0")
                set(_active FALSE)
            endif()
            continue()
        elseif(_trimmed MATCHES "^#[ \t]*ifdef[ \t]+([A-Za-z0-9_]+)")
            set(_sym "${CMAKE_MATCH_1}")
            set(_cond FALSE)
            if("${_sym}" STREQUAL "JOBS" AND _jobs_enabled)
                set(_cond TRUE)
            elseif("${_sym}" STREQUAL "SMALL" AND _small_enabled)
                set(_cond TRUE)
            elseif("${_sym}" STREQUAL "HAVE_GETRLIMIT" AND _getrlimit_enabled)
                set(_cond TRUE)
            endif()
            if(_active AND _cond)
                list(APPEND _active_stack "1")
            else()
                list(APPEND _active_stack "0")
                set(_active FALSE)
            endif()
            continue()
        elseif(_trimmed MATCHES "^#[ \t]*if[ \t]+([A-Za-z0-9_]+)")
            set(_sym "${CMAKE_MATCH_1}")
            set(_cond FALSE)
            if("${_sym}" STREQUAL "JOBS" AND _jobs_enabled)
                set(_cond TRUE)
            endif()
            if(_active AND _cond)
                list(APPEND _active_stack "1")
            else()
                list(APPEND _active_stack "0")
                set(_active FALSE)
            endif()
            continue()
        elseif(_trimmed MATCHES "^#[ \t]*endif")
            list(POP_BACK _active_stack)
            list(GET _active_stack -1 _top)
            if("${_top}" STREQUAL "1")
                set(_active TRUE)
            else()
                set(_active FALSE)
            endif()
            continue()
        elseif(_trimmed MATCHES "^#")
            continue()
        endif()

        if(NOT _active)
            continue()
        endif()

        string(REPLACE "__DASH_LBRACK__" "[" _clean_line "${_trimmed}")
        string(REPLACE "__DASH_RBRACK__" "]" _clean_line "${_clean_line}")
        string(REPLACE "__DASH_SEMI__" ";" _clean_line "${_clean_line}")
        string(APPEND _builtins_def_text "${_clean_line}\n")

        string(REGEX MATCHALL "[^ \t]+" _toks "${_trimmed}")
        list(LENGTH _toks _ntoks)
        if(_ntoks LESS 2)
            continue()
        endif()

        list(GET _toks 0 _fn)
        string(APPEND _func_decls "int ${_fn}(int, char **);\n")

        set(_ti 1)
        while(_ti LESS _ntoks)
            list(GET _toks ${_ti} _tok)
            set(_opt "")
            if(_tok MATCHES "^-([a-zA-Z]+)$")
                set(_opt "${CMAKE_MATCH_1}")
                math(EXPR _ti "${_ti} + 1")
                if(_ti GREATER_EQUAL _ntoks)
                    break()
                endif()
                list(GET _toks ${_ti} _tok)
            endif()
            # ASCII sort key: `[` is 0x5B; replace placeholder with `\x5B`-ordered
            # sort token `!LBRACK!`? Wait: `.` (0x2E), `:` (0x3A), `[` (0x5B), `a` (0x61).
            # Note `Z` is 0x5A (between `:` 0x3A and `a` 0x61, and no builtin starts with uppercase!).
            set(_sort_key "${_tok}")
            string(REPLACE "__DASH_LBRACK__" "Z" _sort_key "${_sort_key}")
            list(APPEND _raw_entries "${_sort_key} |${_tok}|${_opt}|${_fn}")
            math(EXPR _ti "${_ti} + 1")
        endwhile()
    endforeach()

    list(SORT _raw_entries)
    list(LENGTH _raw_entries _num_builtins)

    set(_table_rows "")
    set(_seen_funcs "")
    set(_macro_lines "")
    set(_b_idx 0)

    foreach(_entry IN LISTS _raw_entries)
        string(REPLACE "|" ";" _parts "${_entry}")
        list(GET _parts 1 _cmd_tok)
        list(GET _parts 2 _opt)
        list(GET _parts 3 _fn)

        string(REPLACE "__DASH_LBRACK__" "[" _cmd_name "${_cmd_tok}")
        string(REPLACE "__DASH_RBRACK__" "]" _cmd_name "${_cmd_name}")
        string(REPLACE "__DASH_SEMI__" ";" _cmd_name "${_cmd_name}")

        set(_fn_ptr "${_fn}")
        if(_opt MATCHES "n")
            set(_fn_ptr "NULL")
        endif()

        set(_mask 0)
        if(_opt MATCHES "s")
            math(EXPR _mask "${_mask} + 1")
        endif()
        if(_opt MATCHES "[su]")
            math(EXPR _mask "${_mask} + 2")
        endif()
        if(_opt MATCHES "a")
            math(EXPR _mask "${_mask} + 4")
        endif()

        string(APPEND _table_rows "\t{ \"${_cmd_name}\", ${_fn_ptr}, ${_mask} },\n")

        if(NOT "${_fn}" IN_LIST _seen_funcs)
            list(APPEND _seen_funcs "${_fn}")
            string(TOUPPER "${_fn}" _fn_upper)
            list(APPEND _macro_lines "#define ${_fn_upper} (builtincmd + ${_b_idx})")
        endif()

        math(EXPR _b_idx "${_b_idx} + 1")
    endforeach()

    list(SORT _macro_lines)
    set(_macros_text "")
    foreach(_ml IN LISTS _macro_lines)
        string(APPEND _macros_text "${_ml}\n")
    endforeach()

    set(_builtins_c "/*
 * This file was generated out-of-tree by GenerateDashHeaders.cmake (mkbuiltins).
 */

#include \"shell.h\"
#include \"builtins.h\"

${_func_decls}
const struct builtincmd builtincmd[] = {
${_table_rows}};

#if (defined(_WIN32) || defined(_MSC_VER)) && !defined(__DOS__) && !defined(__MSDOS__)
struct _dash_wine_subshell_save _g_dash_wine_save_slots[18];
#endif
")

    set(_builtins_h "/*
 * This file was generated out-of-tree by GenerateDashHeaders.cmake (mkbuiltins).
 */
#ifndef DASH_WINDOWS_GENERATED_BUILTINS_H
#define DASH_WINDOWS_GENERATED_BUILTINS_H

${_macros_text}
#define NUMBUILTINS ${_num_builtins}

#define BUILTIN_SPECIAL 0x1
#define BUILTIN_REGULAR 0x2
#define BUILTIN_ASSIGN 0x4

struct builtincmd {
\tconst char *name;
\tint (*builtin)(int, char **);
\tunsigned flags;
};

extern const struct builtincmd builtincmd[];

#if defined(_DASH_WINE_FORKSHELL_BRIDGE) && defined(FORK_NOJOB) && !defined(forkshell)
#define forkshell(jp, n, mode) _DASH_WINE_FORKSHELL_BRIDGE(jp, n, mode)
#endif

#endif /* DASH_WINDOWS_GENERATED_BUILTINS_H */
")

    _dash_windows_write_if_changed("${_gen_dir}/builtins.def" "${_builtins_def_text}")
    _dash_windows_write_if_changed("${_gen_dir}/builtins.c" "${_builtins_c}")
    _dash_windows_write_if_changed("${_gen_dir}/builtins.h" "${_builtins_h}")
endfunction()

# Internal helper: locates a compiled host tool binary in `${_bld_dir}`.
function(_dash_windows_find_host_tool _bld_dir _tool_name _out_var)
    foreach(_cand
        "${_bld_dir}/${_tool_name}"
        "${_bld_dir}/${_tool_name}.exe"
        "${_bld_dir}/Release/${_tool_name}.exe"
        "${_bld_dir}/Release/${_tool_name}"
        "${_bld_dir}/Debug/${_tool_name}.exe"
        "${_bld_dir}/Debug/${_tool_name}"
    )
        if(EXISTS "${_cand}" AND NOT IS_DIRECTORY "${_cand}")
            set(${_out_var} "${_cand}" PARENT_SCOPE)
            return()
        endif()
    endforeach()
    message(FATAL_ERROR "Failed to locate compiled DASH host bootstrap tool '${_tool_name}' in ${_bld_dir}")
endfunction()

function(dash_windows_generate_headers)
    cmake_parse_arguments(DASH_GEN
        ""
        "DASH_SOURCE_DIR;GENERATED_DIR;HOST_TOOLS_DIR;CDD_C_TRANSFORM;POSIX_INCLUDES_DIR;OUT_GENERATED_SOURCES;OUT_GENERATED_HEADERS"
        "CORE_SOURCES"
        ${ARGN}
    )

    if(NOT DASH_GEN_DASH_SOURCE_DIR)
        message(FATAL_ERROR "dash_windows_generate_headers: DASH_SOURCE_DIR is required")
    endif()
    if(NOT DASH_GEN_CORE_SOURCES)
        message(FATAL_ERROR "dash_windows_generate_headers: CORE_SOURCES is required")
    endif()
    if(NOT DASH_GEN_GENERATED_DIR)
        set(DASH_GEN_GENERATED_DIR "${CMAKE_BINARY_DIR}/dash_generated")
    endif()
    if(NOT DASH_GEN_HOST_TOOLS_DIR)
        set(DASH_GEN_HOST_TOOLS_DIR "${CMAKE_BINARY_DIR}/dash_host_tools")
    endif()

    if(EXISTS "${DASH_GEN_DASH_SOURCE_DIR}/CMakeLists.txt")
        message(FATAL_ERROR "Upstream DASH checkout at ${DASH_GEN_DASH_SOURCE_DIR} must remain pristine (unexpected CMakeLists.txt found)")
    endif()

    file(MAKE_DIRECTORY "${DASH_GEN_GENERATED_DIR}")
    file(MAKE_DIRECTORY "${DASH_GEN_HOST_TOOLS_DIR}/src")
    file(MAKE_DIRECTORY "${DASH_GEN_HOST_TOOLS_DIR}/build")

    # 1. Generate config.h, token.h, token_vars.h, builtins.def, builtins.h, builtins.c
    _dash_windows_generate_config_h("${DASH_GEN_GENERATED_DIR}")
    _dash_windows_generate_tokens("${DASH_GEN_DASH_SOURCE_DIR}" "${DASH_GEN_GENERATED_DIR}")
    _dash_windows_generate_builtins("${DASH_GEN_DASH_SOURCE_DIR}" "${DASH_GEN_GENERATED_DIR}")

    # 2. Prepare target-accurate Windows signal definitions for cross-compiled mksignames
    set(_mksignames_extra_inc "")
    if(WIN32 AND NOT CMAKE_HOST_WIN32)
        set(_win32_sig_dir "${DASH_GEN_HOST_TOOLS_DIR}/win32_sig_inc")
        _dash_windows_write_if_changed("${_win32_sig_dir}/signal.h" "/*
 * Target Windows + auto-win-msvc signal number definitions for host mksignames.
 */
#ifndef DASH_HOST_WIN32_SIGNAL_H
#define DASH_HOST_WIN32_SIGNAL_H

#define SIGHUP    1
#define SIGINT    2
#define SIGQUIT   3
#define SIGILL    4
#define SIGTRAP   5
#define SIGBUS    7
#define SIGFPE    8
#define SIGKILL   9
#define SIGUSR1   10
#define SIGSEGV   11
#define SIGUSR2   12
#define SIGPIPE   13
#define SIGALRM   14
#define SIGTERM   15
#define SIGCHLD   17
#define SIGCONT   18
#define SIGSTOP   19
#define SIGTSTP   20
#define SIGTTIN   21
#define SIGABRT   22
#define SIGURG    23
#define SIGXCPU   24
#define SIGXFSZ   25
#define SIGVTALRM 26
#define SIGPROF   27
#define SIGWINCH  28
#define SIGIO     29
#define SIGPOLL   29
#define SIGSYS    31
#define NSIG      32

#endif /* DASH_HOST_WIN32_SIGNAL_H */
")
        set(_mksignames_extra_inc "${_win32_sig_dir}")
    elseif(CMAKE_HOST_WIN32 AND DASH_GEN_POSIX_INCLUDES_DIR)
        set(_mksignames_extra_inc "${DASH_GEN_POSIX_INCLUDES_DIR}")
    endif()

    # 3. Prepare host mkinit source (pristine on POSIX hosts; cdd-c-transformed on native Win32 MSVC host)
    set(_mkinit_src "${DASH_GEN_DASH_SOURCE_DIR}/src/mkinit.c")
    set(_mkinit_extra_inc "")
    if(CMAKE_HOST_WIN32 AND DASH_GEN_CDD_C_TRANSFORM)
        set(_mkinit_host_c "${DASH_GEN_HOST_TOOLS_DIR}/src/mkinit_host.c")
        execute_process(
            COMMAND "${DASH_GEN_CDD_C_TRANSFORM}"
                --target-msvc=modern
                --with-auto-win-msvc
                "${DASH_GEN_DASH_SOURCE_DIR}/src/mkinit.c"
                -o "${_mkinit_host_c}"
            RESULT_VARIABLE _mkinit_tx_rc
        )
        if(NOT _mkinit_tx_rc EQUAL 0)
            message(FATAL_ERROR "Failed to transform mkinit.c for native Windows host (${_mkinit_tx_rc})")
        endif()
        set(_mkinit_src "${_mkinit_host_c}")
        if(DASH_GEN_POSIX_INCLUDES_DIR)
            set(_mkinit_extra_inc "${DASH_GEN_POSIX_INCLUDES_DIR}")
        endif()
    endif()

    file(TO_CMAKE_PATH "${DASH_GEN_DASH_SOURCE_DIR}" _dash_src_cmake)
    file(TO_CMAKE_PATH "${DASH_GEN_GENERATED_DIR}" _dash_gen_cmake)
    file(TO_CMAKE_PATH "${_mkinit_src}" _mkinit_src_cmake)
    file(TO_CMAKE_PATH "${_mksignames_extra_inc}" _mksignames_inc_cmake)
    file(TO_CMAKE_PATH "${_mkinit_extra_inc}" _mkinit_inc_cmake)

    # Create a clean staging directory for mksyntax headers so mksyntax always
    # resolves our freshly generated token.h rather than any untracked file in DASH_SOURCE_DIR.
    set(_mksyntax_inc_dir "${DASH_GEN_HOST_TOOLS_DIR}/mksyntax_inc")
    file(MAKE_DIRECTORY "${_mksyntax_inc_dir}")
    file(COPY_FILE "${DASH_GEN_DASH_SOURCE_DIR}/src/parser.h" "${_mksyntax_inc_dir}/parser.h" ONLY_IF_DIFFERENT)
    file(COPY_FILE "${DASH_GEN_GENERATED_DIR}/token.h" "${_mksyntax_inc_dir}/token.h" ONLY_IF_DIFFERENT)
    file(TO_CMAKE_PATH "${_mksyntax_inc_dir}" _mksyntax_inc_cmake)

    set(_host_cmakelists "cmake_minimum_required(VERSION 3.20)
project(dash_host_tools LANGUAGES C)

add_executable(mknodes \"${_dash_src_cmake}/src/mknodes.c\")
target_compile_definitions(mknodes PRIVATE BSD=1 SHELL=1)

add_executable(mksyntax \"${_dash_src_cmake}/src/mksyntax.c\")
target_include_directories(mksyntax PRIVATE \"${_mksyntax_inc_cmake}\" \"${_dash_gen_cmake}\")
target_compile_definitions(mksyntax PRIVATE BSD=1 SHELL=1)

add_executable(mksignames \"${_dash_src_cmake}/src/mksignames.c\")
target_compile_definitions(mksignames PRIVATE BSD=1 SHELL=1)
if(NOT \"${_mksignames_inc_cmake}\" STREQUAL \"\")
    target_include_directories(mksignames BEFORE PRIVATE \"${_mksignames_inc_cmake}\")
endif()

add_executable(mkinit \"${_mkinit_src_cmake}\")
target_compile_definitions(mkinit PRIVATE BSD=1 SHELL=1)
if(NOT \"${_mkinit_inc_cmake}\" STREQUAL \"\")
    target_include_directories(mkinit BEFORE PRIVATE \"${_mkinit_inc_cmake}\")
endif()
if(MSVC)
    target_compile_definitions(mkinit PRIVATE _CRT_SECURE_NO_WARNINGS _CRT_NONSTDC_NO_DEPRECATE)
    target_compile_definitions(mknodes PRIVATE _CRT_SECURE_NO_WARNINGS)
    target_compile_definitions(mksyntax PRIVATE _CRT_SECURE_NO_WARNINGS)
    target_compile_definitions(mksignames PRIVATE _CRT_SECURE_NO_WARNINGS)
endif()
")
    _dash_windows_write_if_changed("${DASH_GEN_HOST_TOOLS_DIR}/src/CMakeLists.txt" "${_host_cmakelists}")

    message(STATUS "[dash-windows] Configuring & compiling host bootstrap tools in ${DASH_GEN_HOST_TOOLS_DIR}")
    execute_process(
        COMMAND "${CMAKE_COMMAND}" -E env
            --unset=CC
            --unset=CXX
            --unset=CFLAGS
            --unset=CXXFLAGS
            --unset=LDFLAGS
            --unset=RC
            --unset=AR
            --unset=RANLIB
            --unset=CMAKE_TOOLCHAIN_FILE
            "${CMAKE_COMMAND}"
            -S "${DASH_GEN_HOST_TOOLS_DIR}/src"
            -B "${DASH_GEN_HOST_TOOLS_DIR}/build"
            -DCMAKE_BUILD_TYPE=Release
        RESULT_VARIABLE _ht_cfg_rc
    )
    if(NOT _ht_cfg_rc EQUAL 0)
        message(FATAL_ERROR "Failed to configure DASH host bootstrap tools (${_ht_cfg_rc})")
    endif()

    execute_process(
        COMMAND "${CMAKE_COMMAND}" --build "${DASH_GEN_HOST_TOOLS_DIR}/build" --config Release -j4
        RESULT_VARIABLE _ht_bld_rc
    )
    if(NOT _ht_bld_rc EQUAL 0)
        message(FATAL_ERROR "Failed to compile DASH host bootstrap tools (${_ht_bld_rc})")
    endif()

    _dash_windows_find_host_tool("${DASH_GEN_HOST_TOOLS_DIR}/build" "mknodes" _mknodes_bin)
    _dash_windows_find_host_tool("${DASH_GEN_HOST_TOOLS_DIR}/build" "mksyntax" _mksyntax_bin)
    _dash_windows_find_host_tool("${DASH_GEN_HOST_TOOLS_DIR}/build" "mksignames" _mksignames_bin)
    _dash_windows_find_host_tool("${DASH_GEN_HOST_TOOLS_DIR}/build" "mkinit" _mkinit_bin)

    # 4. Run mknodes, mksyntax, mksignames, and mkinit out-of-tree in GENERATED_DIR
    execute_process(
        COMMAND "${_mknodes_bin}"
            "${DASH_GEN_DASH_SOURCE_DIR}/src/nodetypes"
            "${DASH_GEN_DASH_SOURCE_DIR}/src/nodes.c.pat"
        WORKING_DIRECTORY "${DASH_GEN_GENERATED_DIR}"
        RESULT_VARIABLE _mknodes_rc
    )
    if(NOT _mknodes_rc EQUAL 0)
        message(FATAL_ERROR "mknodes failed (${_mknodes_rc})")
    endif()
    file(APPEND "${DASH_GEN_GENERATED_DIR}/nodes.h"
"\n#if defined(_DASH_WINE_FORKSHELL_BRIDGE) && defined(FORK_NOJOB) && !defined(forkshell)\n#define forkshell(jp, n, mode) _DASH_WINE_FORKSHELL_BRIDGE(jp, n, mode)\n#endif\n#if defined(_DASH_WINE_FORKSHELL_BRIDGE) && defined(FORK_NOJOB) && defined(EXP_FULL) && defined(EV_EXIT) && !defined(evalbackcmd)\n#define evalbackcmd(cmd, res) \\\n\tdo { \\\n\t\tif (_dash_has_native_fork()) { \\\n\t\t\t(evalbackcmd)((cmd), (res)); \\\n\t\t} else { \\\n\t\t\tint _dw_off = startloc; \\\n\t\t\tstruct nodelist *_dw_argbackq = argbackq; \\\n\t\t\tstruct ifsregion _dw_ifsfirst = ifsfirst; \\\n\t\t\tstruct ifsregion *_dw_ifslastp = ifslastp; \\\n\t\t\tstruct arglist _dw_exparg = exparg; \\\n\t\t\tifsfirst.next = NULL; \\\n\t\t\tifslastp = NULL; \\\n\t\t\t(evalbackcmd)((cmd), (res)); \\\n\t\t\tpopstackmark(&smark); \\\n\t\t\texpdest = (char *)stackblock() + _dw_off; \\\n\t\t\targbackq = _dw_argbackq; \\\n\t\t\tifsfirst = _dw_ifsfirst; \\\n\t\t\tifslastp = _dw_ifslastp; \\\n\t\t\texparg = _dw_exparg; \\\n\t\t} \\\n\t} while (0)\n#endif\n"
    )

    execute_process(
        COMMAND "${_mksyntax_bin}"
        WORKING_DIRECTORY "${DASH_GEN_GENERATED_DIR}"
        RESULT_VARIABLE _mksyntax_rc
    )
    if(NOT _mksyntax_rc EQUAL 0)
        message(FATAL_ERROR "mksyntax failed (${_mksyntax_rc})")
    endif()

    execute_process(
        COMMAND "${_mksignames_bin}"
        WORKING_DIRECTORY "${DASH_GEN_GENERATED_DIR}"
        RESULT_VARIABLE _mksignames_rc
    )
    if(NOT _mksignames_rc EQUAL 0)
        message(FATAL_ERROR "mksignames failed (${_mksignames_rc})")
    endif()

    execute_process(
        COMMAND "${_mkinit_bin}" ${DASH_GEN_CORE_SOURCES}
        WORKING_DIRECTORY "${DASH_GEN_GENERATED_DIR}"
        RESULT_VARIABLE _mkinit_rc
    )
    if(NOT _mkinit_rc EQUAL 0)
        message(FATAL_ERROR "mkinit failed (${_mkinit_rc})")
    endif()

    set(_gen_srcs
        "${DASH_GEN_GENERATED_DIR}/builtins.c"
        "${DASH_GEN_GENERATED_DIR}/init.c"
        "${DASH_GEN_GENERATED_DIR}/nodes.c"
        "${DASH_GEN_GENERATED_DIR}/signames.c"
        "${DASH_GEN_GENERATED_DIR}/syntax.c"
    )
    set(_gen_hdrs
        "${DASH_GEN_GENERATED_DIR}/config.h"
        "${DASH_GEN_GENERATED_DIR}/builtins.h"
        "${DASH_GEN_GENERATED_DIR}/nodes.h"
        "${DASH_GEN_GENERATED_DIR}/syntax.h"
        "${DASH_GEN_GENERATED_DIR}/token.h"
        "${DASH_GEN_GENERATED_DIR}/token_vars.h"
    )

    set_source_files_properties(${_gen_srcs} ${_gen_hdrs} PROPERTIES GENERATED TRUE)

    if(DASH_GEN_OUT_GENERATED_SOURCES)
        set(${DASH_GEN_OUT_GENERATED_SOURCES} "${_gen_srcs}" PARENT_SCOPE)
    endif()
    if(DASH_GEN_OUT_GENERATED_HEADERS)
        set(${DASH_GEN_OUT_GENERATED_HEADERS} "${_gen_hdrs}" PARENT_SCOPE)
    endif()
endfunction()
