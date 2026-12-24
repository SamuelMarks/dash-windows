#[=======================================================================[.rst:
GenerateDashTables
------------------

Pure CMake out-of-tree Autoconf, token, builtin, and host-bootstrap table
generator for ``dash-windows``.

Emits upstream-faithful DASH build tables (``config.h``, ``token.h``,
``token_vars.h``, ``builtins.def``, ``builtins.c``, ``builtins.h``, and
``dash_host_tools/src/CMakeLists.txt``) strictly inside out-of-tree build
directories without modifying the upstream DASH checkout, without CMake string
or file replacement commands, and without inline C runtime polyfills (which are
delegated exclusively to ``auto-win-msvc`` and ``cdd-c``).

Commands
^^^^^^^^

.. command:: _dash_tables_read_raw_file

  Reads the raw byte contents of ``_filepath`` into ``_out_text`` without list
  semicolon or bracket interpretation.

  Arguments:
    ``_filepath``
      Path to the input file to read.
    ``_out_text``
      Parent-scope variable receiving the raw file contents.
    ``_out_err_code``
      Parent-scope variable receiving ``"OK"`` or ``"MISSING_REQUIRED_FILE"``.
    ``_out_err_msg``
      Parent-scope variable receiving the formatted diagnostic on error.

.. command:: dash_tables_write_if_changed

  Writes ``_content`` to ``_dest_path`` with LF line endings only when the
  destination file is missing or differs from ``_content``.

  Arguments:
    ``_dest_path``
      Target file path to create or update.
    ``_content``
      Exact UTF-8 text payload (ending with ``\n``) to persist.
    ``_out_written``
      Parent-scope variable set to ``TRUE`` if written, or ``FALSE`` if
      unchanged.

.. command:: dash_tables_render_config_h

  Renders a declarative ``configure.ac``-equivalent ``config.h`` header for
  ``_target_system``.

  Arguments:
    ``_target_system``
      Target CMake system name (for example ``"Windows"``, ``"DOS"``, or
      ``"Darwin"``).
    ``_out_config_h``
      Parent-scope variable receiving the complete ``config.h`` text.

.. command:: _dash_tables_process_quotes

  Produces both a ``\"``-escaped string and a quote-stripped string from
  ``_input`` using substring scanning.

  Arguments:
    ``_input``
      Raw token display string from ``mktokens``.
    ``_out_escaped``
      Parent-scope variable receiving ``_input`` with ``"`` escaped as ``\"``.
    ``_out_stripped``
      Parent-scope variable receiving ``_input`` with ``"`` characters removed.

.. command:: dash_tables_render_tokens

  Parses upstream ``src/mktokens`` text and renders ``token.h`` and
  ``token_vars.h``.

  Arguments:
    ``_mktokens_text``
      Raw text contents of upstream ``src/mktokens``.
    ``_out_token_h``
      Parent-scope variable receiving ``token.h`` text.
    ``_out_token_vars_h``
      Parent-scope variable receiving ``token_vars.h`` text.
    ``_out_err_code``
      Parent-scope variable receiving ``"OK"`` or ``"TOKEN_PARSE_ERROR"``.
    ``_out_err_msg``
      Parent-scope variable receiving the formatted diagnostic on error.

.. command:: _dash_tables_strip_c_comments

  Removes ``/* ... */`` C block comments from ``builtins.def.in`` source text.

  Arguments:
    ``_source``
      Raw ``builtins.def.in`` text.
    ``_out_stripped``
      Parent-scope variable receiving comment-stripped text.
    ``_out_err_code``
      Parent-scope variable receiving ``"OK"`` or ``"BUILTINS_PARSE_ERROR"``.
    ``_out_err_msg``
      Parent-scope variable receiving the formatted diagnostic on error.

.. command:: _dash_tables_split_ws

  Splits ``_line`` on spaces, tabs, and carriage returns into indexed scalar
  variables ``${_prefix}_0 .. ${_prefix}_${N-1}`` in the caller's scope.

  Arguments:
    ``_line``
      Single line of text to tokenize on horizontal whitespace.
    ``_out_count``
      Parent-scope variable receiving the token count ``N``.
    ``_prefix``
      Variable name prefix for indexed token outputs in ``PARENT_SCOPE``.

.. command:: _dash_tables_contains_char

  Checks whether ``_haystack`` contains the single character ``_needle``.

  Arguments:
    ``_haystack``
      String to inspect.
    ``_needle``
      Single character to search for.
    ``_out_found``
      Parent-scope variable set to ``TRUE`` if found, or ``FALSE`` otherwise.

.. command:: dash_tables_render_builtins

  Parses upstream ``src/builtins.def.in`` text and renders ``builtins.def``,
  ``builtins.c``, and ``builtins.h`` matching upstream ``mkbuiltins``.

  Arguments:
    ``_builtins_def_in_text``
      Raw text contents of upstream ``src/builtins.def.in``.
    ``_jobs_enabled``
      Boolean flag (``TRUE``/``1`` or ``FALSE``/``0``) controlling ``JOBS``.
    ``_out_builtins_def``
      Parent-scope variable receiving ``builtins.def`` text.
    ``_out_builtins_c``
      Parent-scope variable receiving ``builtins.c`` text.
    ``_out_builtins_h``
      Parent-scope variable receiving ``builtins.h`` text.
    ``_out_err_code``
      Parent-scope variable receiving ``"OK"`` or ``"BUILTINS_PARSE_ERROR"``.
    ``_out_err_msg``
      Parent-scope variable receiving the formatted diagnostic on error.

.. command:: dash_tables_render_host_cmakelists

  Renders the standalone host-compiler ``CMakeLists.txt`` for DASH's four
  code-generation tools (``mknodes``, ``mksyntax``, ``mksignames``, ``mkinit``).

  Arguments:
    ``_dash_source_dir``
      Pristine upstream DASH checkout root.
    ``_generated_dir``
      Out-of-tree generated headers directory.
    ``_mkinit_source``
      Source path for ``mkinit.c`` (or ``cdd-c``-lowered Windows host copy).
    ``_mksyntax_include_dir``
      Staging directory holding ``parser.h`` and ``token.h``.
    ``_mksignames_include_dir``
      Optional extra include directory for ``mksignames`` (or ``""``).
    ``_mkinit_include_dir``
      Optional extra include directory for ``mkinit`` (or ``""``).
    ``_target_system``
      Target CMake system name (for example ``"Windows"`` or ``"DOS"``).
    ``_out_cmakelists``
      Parent-scope variable receiving the complete ``CMakeLists.txt`` text.

.. command:: dash_tables_generate_all

  Generates ``config.h``, ``token.h``, ``token_vars.h``, ``builtins.def``,
  ``builtins.c``, ``builtins.h``, and ``dash_host_tools/src/CMakeLists.txt``.

  Arguments:
    ``_dash_source_dir``
      Pristine upstream DASH checkout root.
    ``_generated_dir``
      Out-of-tree destination directory for generated DASH headers and sources.
    ``_host_tools_src_dir``
      Destination ``src/`` directory for ``dash_host_tools``.
    ``_target_system``
      Target CMake system name (for example ``"Windows"`` or ``"DOS"``).
    ``_mkinit_source``
      Host ``mkinit`` C translation unit path.
    ``_mksyntax_include_dir``
      Staging include directory for ``mksyntax``.
    ``_mksignames_include_dir``
      Optional extra include directory for ``mksignames`` (or ``""``).
    ``_mkinit_include_dir``
      Optional extra include directory for ``mkinit`` (or ``""``).
    ``_out_err_code``
      Parent-scope variable receiving ``"OK"`` or a ``DASH_WINDOWS_ERROR_CODES``
      identifier on failure.
    ``_out_err_msg``
      Parent-scope variable receiving ``""`` or the formatted error message.
#]=======================================================================]

include_guard(GLOBAL)

include("${CMAKE_CURRENT_LIST_DIR}/DashErrors.cmake")

set(_DASH_TABLES_TEMPLATE_PATH "${CMAKE_CURRENT_LIST_DIR}/DashContentTemplate.in")

function(_dash_tables_read_raw_file _filepath _out_text _out_err_code _out_err_msg)
    if(NOT EXISTS "${_filepath}" OR IS_DIRECTORY "${_filepath}")
        dash_error_set(
            "MISSING_REQUIRED_FILE"
            "Missing required file at ${_filepath}"
            _ec
            _em
        )
        set(${_out_text} "" PARENT_SCOPE)
        set(${_out_err_code} "${_ec}" PARENT_SCOPE)
        set(${_out_err_msg} "${_em}" PARENT_SCOPE)
        return()
    endif()

    execute_process(
        COMMAND "${CMAKE_COMMAND}" -E cat "${_filepath}"
        OUTPUT_VARIABLE _raw_content
        ERROR_QUIET
    )
    set(${_out_text} "${_raw_content}" PARENT_SCOPE)
    dash_error_clear(_ok_code _ok_msg)
    set(${_out_err_code} "${_ok_code}" PARENT_SCOPE)
    set(${_out_err_msg} "${_ok_msg}" PARENT_SCOPE)
endfunction()

function(dash_tables_write_if_changed _dest_path _content _out_written)
    get_filename_component(_dest_dir "${_dest_path}" DIRECTORY)
    file(MAKE_DIRECTORY "${_dest_dir}")

    if(EXISTS "${_dest_path}" AND NOT IS_DIRECTORY "${_dest_path}")
        execute_process(
            COMMAND "${CMAKE_COMMAND}" -E cat "${_dest_path}"
            OUTPUT_VARIABLE _existing_content
            ERROR_QUIET
        )
        if("${_existing_content}" STREQUAL "${_content}")
            set(${_out_written} FALSE PARENT_SCOPE)
            return()
        endif()
    endif()

    string(LENGTH "${_content}" _content_len)
    math(EXPR _body_len "${_content_len} - 1")
    string(SUBSTRING "${_content}" 0 ${_body_len} _DASH_FILE_CONTENT)
    configure_file(
        "${_DASH_TABLES_TEMPLATE_PATH}"
        "${_dest_path}"
        @ONLY
        NEWLINE_STYLE LF
    )
    set(${_out_written} TRUE PARENT_SCOPE)
endfunction()

function(dash_tables_render_config_h _target_system _out_config_h)
    string(TOUPPER "${_target_system}" _sys_upper)
    if("${_sys_upper}" STREQUAL "DOS")
        set(_jobs_val "0")
        set(_dupfd_cloexec_val "0")
        set(_bshell "dash.exe")
        set(_devnull "NUL")
        set(_tty "CON")
    elseif("${_sys_upper}" STREQUAL "WINDOWS")
        set(_jobs_val "1")
        set(_dupfd_cloexec_val "0")
        set(_bshell "dash.exe")
        set(_devnull "NUL")
        set(_tty "CON")
    else()
        set(_jobs_val "1")
        set(_dupfd_cloexec_val "1")
        set(_bshell "/bin/sh")
        set(_devnull "/dev/null")
        set(_tty "/dev/tty")
    endif()

    set(_cfg "")
    string(APPEND _cfg
        "/*\n"
        " * Automatically generated out-of-tree from upstream DASH configure.ac.\n"
        " * C compatibility lowering and POSIX runtime support are delegated to\n"
        " * auto-win-msvc and cdd-c.\n"
        " */\n"
        "#ifndef DASH_WINDOWS_GENERATED_CONFIG_H\n"
        "#define DASH_WINDOWS_GENERATED_CONFIG_H\n\n"
        "#ifndef HAVE_CONFIG_H\n"
        "#define HAVE_CONFIG_H 1\n"
        "#endif\n\n"
        "#ifndef _GNU_SOURCE\n"
        "#define _GNU_SOURCE 1\n"
        "#endif\n\n"
        "#ifndef _DEFAULT_SOURCE\n"
        "#define _DEFAULT_SOURCE 1\n"
        "#endif\n\n"
        "#ifndef BSD\n"
        "#define BSD 1\n"
        "#endif\n\n"
        "#ifndef SHELL\n"
        "#define SHELL 1\n"
        "#endif\n\n"
        "#ifndef SMALL\n"
        "#define SMALL 1\n"
        "#endif\n\n"
        "#ifndef WITH_LINENO\n"
        "#define WITH_LINENO 1\n"
        "#endif\n\n"
        "#ifndef IFS_BROKEN\n"
        "#define IFS_BROKEN 1\n"
        "#endif\n\n"
        "#ifndef JOBS\n"
        "#define JOBS ${_jobs_val}\n"
        "#endif\n\n"
        "#define HAVE_ALLOCA_H 1\n"
        "#define HAVE_PATHS_H 1\n"
        "#define HAVE_SYS_WAIT_H 1\n"
        "#define HAVE_BSEARCH 1\n"
        "#define HAVE_FACCESSAT 1\n"
        "#define HAVE_GETPWNAM 1\n"
        "#define HAVE_GETRLIMIT 1\n"
        "#define HAVE_ISALPHA 1\n"
        "#define HAVE_KILLPG 1\n"
        "#define HAVE_MEMFD_CREATE 1\n"
        "#define HAVE_MEMRCHR 1\n"
        "#define HAVE_MEMPCPY 1\n"
        "#define HAVE_SIGSETMASK 1\n"
        "#define HAVE_STPCPY 1\n"
        "#define HAVE_STRCHRNUL 1\n"
        "#define HAVE_STRSIGNAL 1\n"
        "#define HAVE_STRTOD 1\n"
        "#define HAVE_STRTOIMAX 1\n"
        "#define HAVE_STRTOUMAX 1\n"
        "#define HAVE_SYSCONF 1\n"
        "#define HAVE_WAIT3 1\n"
        "#define HAVE_DECL_ISBLANK 1\n"
        "#define HAVE_F_DUPFD_CLOEXEC ${_dupfd_cloexec_val}\n"
        "#define USE_MEMFD_CREATE 0\n"
        "#define USE_TEE 0\n\n"
        "#ifndef _PATH_BSHELL\n"
        "#define _PATH_BSHELL \"${_bshell}\"\n"
        "#endif\n"
        "#ifndef _PATH_DEVNULL\n"
        "#define _PATH_DEVNULL \"${_devnull}\"\n"
        "#endif\n"
        "#ifndef _PATH_TTY\n"
        "#define _PATH_TTY \"${_tty}\"\n"
        "#endif\n\n"
        "#ifndef PATH_MAX\n"
        "#define PATH_MAX 4096\n"
        "#endif\n\n"
        "#define stat64 stat\n"
        "#define fstat64 fstat\n"
        "#define lstat64 lstat\n"
        "#define open64 open\n"
        "#define readdir64 readdir\n"
        "#define dirent64 dirent\n"
        "#define glob64_t glob_t\n"
        "#define glob64 glob\n"
        "#define globfree64 globfree\n\n"
        "#endif /* DASH_WINDOWS_GENERATED_CONFIG_H */\n"
    )
    set(${_out_config_h} "${_cfg}" PARENT_SCOPE)
endfunction()

function(_dash_tables_process_quotes _input _out_escaped _out_stripped)
    set(_esc "")
    set(_str "")
    set(_cur "${_input}")
    while(TRUE)
        string(FIND "${_cur}" "\"" _qpos)
        if(_qpos EQUAL -1)
            string(APPEND _esc "${_cur}")
            string(APPEND _str "${_cur}")
            break()
        endif()
        string(SUBSTRING "${_cur}" 0 ${_qpos} _prefix)
        string(APPEND _esc "${_prefix}\\\"")
        string(APPEND _str "${_prefix}")
        math(EXPR _after_q "${_qpos} + 1")
        string(SUBSTRING "${_cur}" ${_after_q} -1 _cur)
    endwhile()
    set(${_out_escaped} "${_esc}" PARENT_SCOPE)
    set(${_out_stripped} "${_str}" PARENT_SCOPE)
endfunction()

function(dash_tables_render_tokens _mktokens_text _out_token_h _out_token_vars_h _out_err_code _out_err_msg)
    set(_in_table FALSE)
    set(_terminated FALSE)
    set(_token_h "")
    set(_end_flags "")
    set(_tok_names "")
    set(_num_kw 0)
    set(_kwdoffset -1)
    set(_in_keywords FALSE)
    set(_idx 0)

    set(_rem "${_mktokens_text}")
    while(NOT "${_rem}" STREQUAL "")
        string(FIND "${_rem}" "\n" _nl_pos)
        if(_nl_pos EQUAL -1)
            set(_raw_line "${_rem}")
            set(_rem "")
        else()
            string(SUBSTRING "${_rem}" 0 ${_nl_pos} _raw_line)
            math(EXPR _next_pos "${_nl_pos} + 1")
            string(SUBSTRING "${_rem}" ${_next_pos} -1 _rem)
        endif()

        string(LENGTH "${_raw_line}" _rlen)
        if(_rlen GREATER 0)
            math(EXPR _rlast "${_rlen} - 1")
            string(SUBSTRING "${_raw_line}" ${_rlast} 1 _rtail)
            if("${_rtail}" STREQUAL "\r")
                string(SUBSTRING "${_raw_line}" 0 ${_rlast} _raw_line)
            endif()
        endif()

        if(NOT _in_table)
            string(FIND "${_raw_line}" "<<\\!" _heredoc_idx)
            if(NOT _heredoc_idx EQUAL -1)
                set(_in_table TRUE)
            endif()
        elseif("${_raw_line}" STREQUAL "!")
            set(_terminated TRUE)
            break()
        elseif("${_raw_line}" MATCHES "^([^ \t]+)[ \t]+([01])[ \t]+(.+)$")
            set(_macro_name "${CMAKE_MATCH_1}")
            set(_end_flag "${CMAKE_MATCH_2}")
            set(_display "${CMAKE_MATCH_3}")

            string(APPEND _token_h "#define ${_macro_name} ${_idx}\n")
            string(APPEND _end_flags "\t${_end_flag},\n")

            _dash_tables_process_quotes("${_display}" _escaped_disp _stripped_disp)
            string(APPEND _tok_names "\t\"${_escaped_disp}\",\n")

            if("${_macro_name}" STREQUAL "TNOT")
                set(_kwdoffset ${_idx})
                set(_in_keywords TRUE)
            endif()
            if(_in_keywords)
                set(_kw_${_num_kw} "${_stripped_disp}")
                math(EXPR _num_kw "${_num_kw} + 1")
            endif()
            math(EXPR _idx "${_idx} + 1")
        else()
            dash_error_set(
                "TOKEN_PARSE_ERROR"
                "Malformed token specification line in mktokens: '${_raw_line}'"
                _ec
                _em
            )
            set(${_out_token_h} "" PARENT_SCOPE)
            set(${_out_token_vars_h} "" PARENT_SCOPE)
            set(${_out_err_code} "${_ec}" PARENT_SCOPE)
            set(${_out_err_msg} "${_em}" PARENT_SCOPE)
            return()
        endif()
    endwhile()

    if(NOT _in_table OR NOT _terminated OR _kwdoffset LESS 0)
        dash_error_set(
            "TOKEN_PARSE_ERROR"
            "Failed to extract complete token table and TNOT keyword offset from mktokens"
            _ec
            _em
        )
        set(${_out_token_h} "" PARENT_SCOPE)
        set(${_out_token_vars_h} "" PARENT_SCOPE)
        set(${_out_err_code} "${_ec}" PARENT_SCOPE)
        set(${_out_err_msg} "${_em}" PARENT_SCOPE)
        return()
    endif()

    set(_kwd_rows "")
    math(EXPR _last_kw "${_num_kw} - 1")
    set(_ki 0)
    while(_ki LESS _num_kw)
        if(_ki LESS _last_kw)
            string(APPEND _kwd_rows "\t\"${_kw_${_ki}}\",\n")
        else()
            string(APPEND _kwd_rows "\t\"${_kw_${_ki}}\"\n")
        endif()
        math(EXPR _ki "${_ki} + 1")
    endwhile()

    set(_token_vars_h "")
    string(APPEND _token_vars_h
        "\n/* Array indicating which tokens mark the end of a list */\n"
        "static const char tokendlist[] = {\n"
        "${_end_flags}"
        "};\n\n"
        "static const char *const tokname[] = {\n"
        "${_tok_names}"
        "};\n\n"
        "#define KWDOFFSET ${_kwdoffset}\n\n"
        "static const char *const parsekwd[] = {\n"
        "${_kwd_rows}"
        "};\n"
    )

    set(${_out_token_h} "${_token_h}" PARENT_SCOPE)
    set(${_out_token_vars_h} "${_token_vars_h}" PARENT_SCOPE)
    dash_error_clear(_ok_code _ok_msg)
    set(${_out_err_code} "${_ok_code}" PARENT_SCOPE)
    set(${_out_err_msg} "${_ok_msg}" PARENT_SCOPE)
endfunction()

function(_dash_tables_strip_c_comments _source _out_stripped _out_err_code _out_err_msg)
    set(_acc "")
    set(_rem "${_source}")
    while(TRUE)
        string(FIND "${_rem}" "/*" _open_idx)
        if(_open_idx EQUAL -1)
            string(APPEND _acc "${_rem}")
            break()
        endif()
        string(SUBSTRING "${_rem}" 0 ${_open_idx} _before)
        string(APPEND _acc "${_before}")
        math(EXPR _after_open "${_open_idx} + 2")
        string(SUBSTRING "${_rem}" ${_after_open} -1 _tail)
        string(FIND "${_tail}" "*/" _close_rel)
        if(_close_rel EQUAL -1)
            dash_error_set(
                "BUILTINS_PARSE_ERROR"
                "Unterminated C block comment in builtins.def.in"
                _ec
                _em
            )
            set(${_out_stripped} "" PARENT_SCOPE)
            set(${_out_err_code} "${_ec}" PARENT_SCOPE)
            set(${_out_err_msg} "${_em}" PARENT_SCOPE)
            return()
        endif()
        math(EXPR _after_close "${_close_rel} + 2")
        string(SUBSTRING "${_tail}" ${_after_close} -1 _rem)
    endwhile()

    set(${_out_stripped} "${_acc}" PARENT_SCOPE)
    dash_error_clear(_ok_code _ok_msg)
    set(${_out_err_code} "${_ok_code}" PARENT_SCOPE)
    set(${_out_err_msg} "${_ok_msg}" PARENT_SCOPE)
endfunction()

function(_dash_tables_split_ws _line _out_count _prefix)
    string(LENGTH "${_line}" _llen)
    set(_pos 0)
    set(_cnt 0)
    while(_pos LESS _llen)
        string(SUBSTRING "${_line}" ${_pos} 1 _ch)
        if("${_ch}" STREQUAL " " OR "${_ch}" STREQUAL "\t" OR "${_ch}" STREQUAL "\r")
            math(EXPR _pos "${_pos} + 1")
        else()
            set(_ws_start ${_pos})
            while(_pos LESS _llen)
                string(SUBSTRING "${_line}" ${_pos} 1 _wch)
                if("${_wch}" STREQUAL " " OR "${_wch}" STREQUAL "\t" OR "${_wch}" STREQUAL "\r")
                    break()
                endif()
                math(EXPR _pos "${_pos} + 1")
            endwhile()
            math(EXPR _wlen "${_pos} - ${_ws_start}")
            string(SUBSTRING "${_line}" ${_ws_start} ${_wlen} _tok)
            set(${_prefix}_${_cnt} "${_tok}" PARENT_SCOPE)
            math(EXPR _cnt "${_cnt} + 1")
        endif()
    endwhile()
    set(${_out_count} ${_cnt} PARENT_SCOPE)
endfunction()

function(_dash_tables_contains_char _haystack _needle _out_found)
    string(FIND "${_haystack}" "${_needle}" _cpos)
    if(_cpos EQUAL -1)
        set(${_out_found} FALSE PARENT_SCOPE)
    else()
        set(${_out_found} TRUE PARENT_SCOPE)
    endif()
endfunction()

function(dash_tables_render_builtins
    _builtins_def_in_text
    _jobs_enabled
    _out_builtins_def
    _out_builtins_c
    _out_builtins_h
    _out_err_code
    _out_err_msg
)
    _dash_tables_strip_c_comments("${_builtins_def_in_text}" _stripped _cec _cem)
    if(NOT "${_cec}" STREQUAL "OK")
        set(${_out_builtins_def} "" PARENT_SCOPE)
        set(${_out_builtins_c} "" PARENT_SCOPE)
        set(${_out_builtins_h} "" PARENT_SCOPE)
        set(${_out_err_code} "${_cec}" PARENT_SCOPE)
        set(${_out_err_msg} "${_cem}" PARENT_SCOPE)
        return()
    endif()

    set(_sym_def_JOBS 1)
    if(_jobs_enabled)
        set(_sym_val_JOBS 1)
    else()
        set(_sym_val_JOBS 0)
    endif()
    set(_sym_def_SMALL 1)
    set(_sym_val_SMALL 1)
    set(_sym_def_HAVE_GETRLIMIT 1)
    set(_sym_val_HAVE_GETRLIMIT 1)

    set(_stack_0 TRUE)
    set(_stack_depth 1)
    set(_def_lines "")
    set(_func_decls "")
    set(_num_specs 0)

    set(_rem "${_stripped}")
    while(NOT "${_rem}" STREQUAL "")
        string(FIND "${_rem}" "\n" _nl_pos)
        if(_nl_pos EQUAL -1)
            set(_raw_line "${_rem}")
            set(_rem "")
        else()
            string(SUBSTRING "${_rem}" 0 ${_nl_pos} _raw_line)
            math(EXPR _next_pos "${_nl_pos} + 1")
            string(SUBSTRING "${_rem}" ${_next_pos} -1 _rem)
        endif()

        string(STRIP "${_raw_line}" _trimmed)
        if(NOT "${_trimmed}" STREQUAL "")
            string(SUBSTRING "${_trimmed}" 0 1 _first_ch)
            math(EXPR _top_idx "${_stack_depth} - 1")
            set(_parent_active "${_stack_${_top_idx}}")

            if("${_first_ch}" STREQUAL "#")
                string(SUBSTRING "${_trimmed}" 1 -1 _after_hash)
                _dash_tables_split_ws("${_after_hash}" _pcnt "_pp")
                set(_directive "")
                if(_pcnt GREATER 0)
                    set(_directive "${_pp_0}")
                endif()

                if("${_directive}" STREQUAL "ifndef" AND _pcnt EQUAL 2)
                    set(_cond FALSE)
                    if(_parent_active AND NOT DEFINED _sym_def_${_pp_1})
                        set(_cond TRUE)
                    endif()
                    set(_stack_${_stack_depth} "${_cond}")
                    math(EXPR _stack_depth "${_stack_depth} + 1")
                elseif("${_directive}" STREQUAL "ifdef" AND _pcnt EQUAL 2)
                    set(_cond FALSE)
                    if(_parent_active AND DEFINED _sym_def_${_pp_1})
                        set(_cond TRUE)
                    endif()
                    set(_stack_${_stack_depth} "${_cond}")
                    math(EXPR _stack_depth "${_stack_depth} + 1")
                elseif("${_directive}" STREQUAL "if" AND _pcnt EQUAL 2)
                    set(_cond FALSE)
                    if(_parent_active AND DEFINED _sym_val_${_pp_1} AND NOT _sym_val_${_pp_1} EQUAL 0)
                        set(_cond TRUE)
                    endif()
                    set(_stack_${_stack_depth} "${_cond}")
                    math(EXPR _stack_depth "${_stack_depth} + 1")
                elseif("${_directive}" STREQUAL "define" AND _pcnt EQUAL 3)
                    if(_parent_active)
                        set(_sym_def_${_pp_1} 1)
                        set(_sym_val_${_pp_1} "${_pp_2}")
                    endif()
                elseif("${_directive}" STREQUAL "endif" AND _pcnt EQUAL 1)
                    if(_stack_depth LESS_EQUAL 1)
                        dash_error_set(
                            "BUILTINS_PARSE_ERROR"
                            "Unmatched #endif in builtins.def.in"
                            _ec
                            _em
                        )
                        set(${_out_builtins_def} "" PARENT_SCOPE)
                        set(${_out_builtins_c} "" PARENT_SCOPE)
                        set(${_out_builtins_h} "" PARENT_SCOPE)
                        set(${_out_err_code} "${_ec}" PARENT_SCOPE)
                        set(${_out_err_msg} "${_em}" PARENT_SCOPE)
                        return()
                    endif()
                    math(EXPR _stack_depth "${_stack_depth} - 1")
                else()
                    dash_error_set(
                        "BUILTINS_PARSE_ERROR"
                        "Unsupported preprocessor directive in builtins.def.in: '${_trimmed}'"
                        _ec
                        _em
                    )
                    set(${_out_builtins_def} "" PARENT_SCOPE)
                    set(${_out_builtins_c} "" PARENT_SCOPE)
                    set(${_out_builtins_h} "" PARENT_SCOPE)
                    set(${_out_err_code} "${_ec}" PARENT_SCOPE)
                    set(${_out_err_msg} "${_em}" PARENT_SCOPE)
                    return()
                endif()
            elseif(_parent_active)
                _dash_tables_split_ws("${_trimmed}" _tcnt "_rtok")
                if(_tcnt LESS 2)
                    dash_error_set(
                        "BUILTINS_PARSE_ERROR"
                        "Malformed builtin definition row: '${_trimmed}'"
                        _ec
                        _em
                    )
                    set(${_out_builtins_def} "" PARENT_SCOPE)
                    set(${_out_builtins_c} "" PARENT_SCOPE)
                    set(${_out_builtins_h} "" PARENT_SCOPE)
                    set(${_out_err_code} "${_ec}" PARENT_SCOPE)
                    set(${_out_err_msg} "${_em}" PARENT_SCOPE)
                    return()
                endif()

                string(APPEND _def_lines "${_trimmed}\n")
                set(_fn_name "${_rtok_0}")
                string(APPEND _func_decls "int ${_fn_name}(int, char **);\n")

                set(_ti 1)
                while(_ti LESS _tcnt)
                    set(_tok "${_rtok_${_ti}}")
                    set(_flags_text "")
                    string(LENGTH "${_tok}" _tok_len)
                    string(SUBSTRING "${_tok}" 0 1 _tok_c0)
                    if("${_tok_c0}" STREQUAL "-" AND _tok_len GREATER 1)
                        string(SUBSTRING "${_tok}" 1 -1 _flags_text)
                        math(EXPR _ti "${_ti} + 1")
                        if(_ti GREATER_EQUAL _tcnt)
                            dash_error_set(
                                "BUILTINS_PARSE_ERROR"
                                "Trailing option flag without builtin name in: '${_trimmed}'"
                                _ec
                                _em
                            )
                            set(${_out_builtins_def} "" PARENT_SCOPE)
                            set(${_out_builtins_c} "" PARENT_SCOPE)
                            set(${_out_builtins_h} "" PARENT_SCOPE)
                            set(${_out_err_code} "${_ec}" PARENT_SCOPE)
                            set(${_out_err_msg} "${_em}" PARENT_SCOPE)
                            return()
                        endif()
                        set(_tok "${_rtok_${_ti}}")
                    endif()

                    set(_spec_cmd_${_num_specs} "${_tok}")
                    set(_spec_fn_${_num_specs} "${_fn_name}")
                    set(_spec_fl_${_num_specs} "${_flags_text}")
                    math(EXPR _num_specs "${_num_specs} + 1")
                    math(EXPR _ti "${_ti} + 1")
                endwhile()
            endif()
        endif()
    endwhile()

    if(NOT _stack_depth EQUAL 1 OR _num_specs EQUAL 0)
        dash_error_set(
            "BUILTINS_PARSE_ERROR"
            "Incomplete or empty builtins.def.in specification"
            _ec
            _em
        )
        set(${_out_builtins_def} "" PARENT_SCOPE)
        set(${_out_builtins_c} "" PARENT_SCOPE)
        set(${_out_builtins_h} "" PARENT_SCOPE)
        set(${_out_err_code} "${_ec}" PARENT_SCOPE)
        set(${_out_err_msg} "${_em}" PARENT_SCOPE)
        return()
    endif()

    # Stable insertion sort on scalar spec arrays by _spec_cmd_${i} (ASCII order)
    set(_si 1)
    while(_si LESS _num_specs)
        set(_key_cmd "${_spec_cmd_${_si}}")
        set(_key_fn "${_spec_fn_${_si}}")
        set(_key_fl "${_spec_fl_${_si}}")
        math(EXPR _sj "${_si} - 1")
        while(_sj GREATER_EQUAL 0)
            set(_prev_cmd "${_spec_cmd_${_sj}}")
            if("${_key_cmd}" STRLESS "${_prev_cmd}")
                math(EXPR _sj_next "${_sj} + 1")
                set(_spec_cmd_${_sj_next} "${_spec_cmd_${_sj}}")
                set(_spec_fn_${_sj_next} "${_spec_fn_${_sj}}")
                set(_spec_fl_${_sj_next} "${_spec_fl_${_sj}}")
                math(EXPR _sj "${_sj} - 1")
            else()
                break()
            endif()
        endwhile()
        math(EXPR _ins_pos "${_sj} + 1")
        set(_spec_cmd_${_ins_pos} "${_key_cmd}")
        set(_spec_fn_${_ins_pos} "${_key_fn}")
        set(_spec_fl_${_ins_pos} "${_key_fl}")
        math(EXPR _si "${_si} + 1")
    endwhile()

    set(_table_rows "")
    set(_unique_fns "")
    set(_bi 0)
    while(_bi LESS _num_specs)
        set(_b_cmd "${_spec_cmd_${_bi}}")
        set(_b_fn "${_spec_fn_${_bi}}")
        set(_b_fl "${_spec_fl_${_bi}}")

        _dash_tables_contains_char("${_b_fl}" "n" _has_n)
        _dash_tables_contains_char("${_b_fl}" "s" _has_s)
        _dash_tables_contains_char("${_b_fl}" "u" _has_u)
        _dash_tables_contains_char("${_b_fl}" "a" _has_a)

        if(_has_n)
            set(_fn_ptr "NULL")
        else()
            set(_fn_ptr "${_b_fn}")
        endif()

        set(_mask 0)
        if(_has_s)
            math(EXPR _mask "${_mask} + 1")
        endif()
        if(_has_s OR _has_u)
            math(EXPR _mask "${_mask} + 2")
        endif()
        if(_has_a)
            math(EXPR _mask "${_mask} + 4")
        endif()

        string(APPEND _table_rows "\t{ \"${_b_cmd}\", ${_fn_ptr}, ${_mask} },\n")
        if(NOT DEFINED _first_idx_${_b_fn})
            set(_first_idx_${_b_fn} ${_bi})
            list(APPEND _unique_fns "${_b_fn}")
        endif()
        math(EXPR _bi "${_bi} + 1")
    endwhile()

    list(SORT _unique_fns)
    set(_macro_lines "")
    foreach(_ufn IN LISTS _unique_fns)
        string(TOUPPER "${_ufn}" _ufn_upper)
        string(APPEND _macro_lines "#define ${_ufn_upper} (builtincmd + ${_first_idx_${_ufn}})\n")
    endforeach()

    set(_builtins_c "")
    string(APPEND _builtins_c
        "/*\n"
        " * This file was generated by the mkbuiltins program.\n"
        " */\n\n"
        "#include \"shell.h\"\n"
        "#include \"builtins.h\"\n\n"
        "${_func_decls}\n"
        "const struct builtincmd builtincmd[] = {\n"
        "${_table_rows}"
        "};\n"
    )

    set(_builtins_h "")
    string(APPEND _builtins_h
        "/*\n"
        " * This file was generated by the mkbuiltins program.\n"
        " */\n\n"
        "${_macro_lines}\n"
        "#define NUMBUILTINS ${_num_specs}\n\n"
        "#define BUILTIN_SPECIAL 0x1\n"
        "#define BUILTIN_REGULAR 0x2\n"
        "#define BUILTIN_ASSIGN 0x4\n\n"
        "struct builtincmd {\n"
        "\tconst char *name;\n"
        "\tint (*builtin)(int, char **);\n"
        "\tunsigned flags;\n"
        "};\n\n"
        "extern const struct builtincmd builtincmd[];\n"
    )

    set(${_out_builtins_def} "${_def_lines}" PARENT_SCOPE)
    set(${_out_builtins_c} "${_builtins_c}" PARENT_SCOPE)
    set(${_out_builtins_h} "${_builtins_h}" PARENT_SCOPE)
    dash_error_clear(_ok_code _ok_msg)
    set(${_out_err_code} "${_ok_code}" PARENT_SCOPE)
    set(${_out_err_msg} "${_ok_msg}" PARENT_SCOPE)
endfunction()

function(dash_tables_render_host_cmakelists
    _dash_source_dir
    _generated_dir
    _mkinit_source
    _mksyntax_include_dir
    _mksignames_include_dir
    _mkinit_include_dir
    _target_system
    _out_cmakelists
)
    file(TO_CMAKE_PATH "${_dash_source_dir}" _dash_src_posix)
    file(TO_CMAKE_PATH "${_generated_dir}" _gen_posix)
    file(TO_CMAKE_PATH "${_mkinit_source}" _mkinit_posix)
    file(TO_CMAKE_PATH "${_mksyntax_include_dir}" _mksyntax_inc_posix)

    string(TOUPPER "${_target_system}" _sys_upper)
    set(_is_win_or_dos FALSE)
    if("${_sys_upper}" STREQUAL "WINDOWS" OR "${_sys_upper}" STREQUAL "DOS")
        set(_is_win_or_dos TRUE)
    endif()

    set(_cml "")
    string(APPEND _cml
        "cmake_minimum_required(VERSION 3.20)\n"
        "project(dash_host_tools LANGUAGES C)\n\n"
        "add_executable(mknodes \"${_dash_src_posix}/src/mknodes.c\")\n"
        "target_compile_definitions(mknodes PRIVATE BSD=1 SHELL=1 AUTO_WIN_MSVC_NO_FUNCTION_MACROS=1)\n\n"
        "add_executable(mksyntax \"${_dash_src_posix}/src/mksyntax.c\")\n"
        "target_include_directories(mksyntax PRIVATE \"${_mksyntax_inc_posix}\" \"${_gen_posix}\")\n"
        "target_compile_definitions(mksyntax PRIVATE BSD=1 SHELL=1 AUTO_WIN_MSVC_NO_FUNCTION_MACROS=1)\n\n"
        "add_executable(mksignames \"${_dash_src_posix}/src/mksignames.c\")\n"
        "target_compile_definitions(mksignames PRIVATE BSD=1 SHELL=1 AUTO_WIN_MSVC_NO_FUNCTION_MACROS=1)\n"
    )

    if(NOT "${_mksignames_include_dir}" STREQUAL "")
        file(TO_CMAKE_PATH "${_mksignames_include_dir}" _mksignames_inc_posix)
        string(APPEND _cml
            "target_include_directories(mksignames BEFORE PRIVATE \"${_mksignames_inc_posix}\")\n"
        )
        if(_is_win_or_dos)
            string(APPEND _cml
                "target_compile_definitions(mksignames PRIVATE AUTO_WIN_MSVC_TARGET_CONSTANTS_ONLY=1)\n"
            )
        endif()
    endif()

    string(APPEND _cml
        "\nadd_executable(mkinit \"${_mkinit_posix}\")\n"
        "target_compile_definitions(mkinit PRIVATE BSD=1 SHELL=1 AUTO_WIN_MSVC_NO_FUNCTION_MACROS=1)\n"
    )

    if(NOT "${_mkinit_include_dir}" STREQUAL "")
        file(TO_CMAKE_PATH "${_mkinit_include_dir}" _mkinit_inc_posix)
        string(APPEND _cml
            "target_include_directories(mkinit BEFORE PRIVATE \"${_mkinit_inc_posix}\")\n"
        )
    endif()

    string(APPEND _cml
        "\nif(MSVC)\n"
        "    target_compile_definitions(mkinit PRIVATE _CRT_SECURE_NO_WARNINGS _CRT_NONSTDC_NO_DEPRECATE)\n"
        "    target_compile_definitions(mknodes PRIVATE _CRT_SECURE_NO_WARNINGS)\n"
        "    target_compile_definitions(mksyntax PRIVATE _CRT_SECURE_NO_WARNINGS)\n"
        "    target_compile_definitions(mksignames PRIVATE _CRT_SECURE_NO_WARNINGS)\n"
        "endif()\n"
    )

    set(${_out_cmakelists} "${_cml}" PARENT_SCOPE)
endfunction()

function(dash_tables_generate_all
    _dash_source_dir
    _generated_dir
    _host_tools_src_dir
    _target_system
    _mkinit_source
    _mksyntax_include_dir
    _mksignames_include_dir
    _mkinit_include_dir
    _out_err_code
    _out_err_msg
)
    _dash_tables_read_raw_file("${_dash_source_dir}/src/mktokens" _mktokens_raw _ec _em)
    if(NOT "${_ec}" STREQUAL "OK")
        set(${_out_err_code} "${_ec}" PARENT_SCOPE)
        set(${_out_err_msg} "${_em}" PARENT_SCOPE)
        return()
    endif()

    _dash_tables_read_raw_file("${_dash_source_dir}/src/builtins.def.in" _bdef_raw _ec _em)
    if(NOT "${_ec}" STREQUAL "OK")
        set(${_out_err_code} "${_ec}" PARENT_SCOPE)
        set(${_out_err_msg} "${_em}" PARENT_SCOPE)
        return()
    endif()

    dash_tables_render_config_h("${_target_system}" _config_h)

    dash_tables_render_tokens("${_mktokens_raw}" _token_h _token_vars_h _ec _em)
    if(NOT "${_ec}" STREQUAL "OK")
        set(${_out_err_code} "${_ec}" PARENT_SCOPE)
        set(${_out_err_msg} "${_em}" PARENT_SCOPE)
        return()
    endif()

    string(TOUPPER "${_target_system}" _sys_upper)
    set(_jobs_enabled TRUE)
    if("${_sys_upper}" STREQUAL "DOS")
        set(_jobs_enabled FALSE)
    endif()

    dash_tables_render_builtins(
        "${_bdef_raw}"
        "${_jobs_enabled}"
        _builtins_def
        _builtins_c
        _builtins_h
        _ec
        _em
    )
    if(NOT "${_ec}" STREQUAL "OK")
        set(${_out_err_code} "${_ec}" PARENT_SCOPE)
        set(${_out_err_msg} "${_em}" PARENT_SCOPE)
        return()
    endif()

    dash_tables_render_host_cmakelists(
        "${_dash_source_dir}"
        "${_generated_dir}"
        "${_mkinit_source}"
        "${_mksyntax_include_dir}"
        "${_mksignames_include_dir}"
        "${_mkinit_include_dir}"
        "${_target_system}"
        _host_cmake
    )

    dash_tables_write_if_changed("${_generated_dir}/config.h" "${_config_h}" _w0)
    dash_tables_write_if_changed("${_generated_dir}/token.h" "${_token_h}" _w1)
    dash_tables_write_if_changed("${_generated_dir}/token_vars.h" "${_token_vars_h}" _w2)
    dash_tables_write_if_changed("${_generated_dir}/builtins.def" "${_builtins_def}" _w3)
    dash_tables_write_if_changed("${_generated_dir}/builtins.c" "${_builtins_c}" _w4)
    dash_tables_write_if_changed("${_generated_dir}/builtins.h" "${_builtins_h}" _w5)
    dash_tables_write_if_changed("${_host_tools_src_dir}/CMakeLists.txt" "${_host_cmake}" _w6)

    dash_error_clear(_ok_code _ok_msg)
    set(${_out_err_code} "${_ok_code}" PARENT_SCOPE)
    set(${_out_err_msg} "${_ok_msg}" PARENT_SCOPE)
endfunction()
