#[=======================================================================[.rst:
TestDashTables
--------------

Pure CMake unit test suite exercising 100% of functions, lines, and branches in
``cmake/DashErrors.cmake`` and ``cmake/GenerateDashTables.cmake``.

Can be executed standalone via ``cmake -P cmake/TestDashTables.cmake`` or via
CTest (``test_dash_cmake_tables``). When ``DASH_TRACE_SUBPROC_FILE`` is passed,
the ``dash_error_raise_if_failed`` fatal-error subprocess test also emits a
``json-v1`` execution trace for full branch-coverage verification.

Commands
^^^^^^^^

.. command:: _dash_assert_eq

  Asserts that ``_actual`` equals ``_expected``.

  Arguments:
    ``_actual``
      Actual string value evaluated under test.
    ``_expected``
      Expected string value.
    ``_label``
      Diagnostic assertion label printed on mismatch.

.. command:: _dash_assert_contains

  Asserts that ``_haystack`` contains ``_needle``.

  Arguments:
    ``_haystack``
      Full string to inspect.
    ``_needle``
      Required substring.
    ``_label``
      Diagnostic assertion label printed when ``_needle`` is absent.

.. command:: _dash_assert_not_contains

  Asserts that ``_haystack`` does not contain ``_needle``.

  Arguments:
    ``_haystack``
      Full string to inspect.
    ``_needle``
      Forbidden substring.
    ``_label``
      Diagnostic assertion label printed when ``_needle`` is present.

.. command:: dash_run_all_cmake_table_tests

  Executes the complete ``DashErrors`` and ``GenerateDashTables`` unit test
  suite in an isolated temporary directory.

  Arguments:
    ``_tmp_root``
      Scratch directory created and removed by the test runner.
#]=======================================================================]

include("${CMAKE_CURRENT_LIST_DIR}/DashErrors.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/GenerateDashTables.cmake")

if(DEFINED DASH_TEST_TRIGGER_FATAL AND "${DASH_TEST_TRIGGER_FATAL}" STREQUAL "1")
    dash_error_raise_if_failed("TOKEN_PARSE_ERROR" "[TOKEN_PARSE_ERROR] deliberate fatal test")
    return()
endif()

function(_dash_assert_eq _actual _expected _label)
    if(NOT "${_actual}" STREQUAL "${_expected}")
        message(FATAL_ERROR "Assertion failed (${_label}):\n  expected: [${_expected}]\n  actual:   [${_actual}]")
    endif()
endfunction()

function(_dash_assert_contains _haystack _needle _label)
    string(FIND "${_haystack}" "${_needle}" _pos)
    if(_pos EQUAL -1)
        message(FATAL_ERROR "Assertion failed (${_label}): missing [${_needle}] in:\n${_haystack}")
    endif()
endfunction()

function(_dash_assert_not_contains _haystack _needle _label)
    string(FIND "${_haystack}" "${_needle}" _pos)
    if(NOT _pos EQUAL -1)
        message(FATAL_ERROR "Assertion failed (${_label}): unexpected [${_needle}] in:\n${_haystack}")
    endif()
endfunction()

function(dash_run_all_cmake_table_tests _tmp_root)
    file(REMOVE_RECURSE "${_tmp_root}")
    file(MAKE_DIRECTORY "${_tmp_root}")

    # 1. DashErrors.cmake coverage (valid, invalid, clear, format, set, raise)
    dash_error_is_valid_code("TOKEN_PARSE_ERROR" _v_ok)
    _dash_assert_eq("${_v_ok}" "TRUE" "valid error code")

    dash_error_is_valid_code("UNKNOWN_MADE_UP_CODE" _v_bad)
    _dash_assert_eq("${_v_bad}" "FALSE" "invalid error code")

    dash_error_format("BUILTINS_PARSE_ERROR" "bad row" _fmt_ok)
    _dash_assert_eq("${_fmt_ok}" "[BUILTINS_PARSE_ERROR] bad row" "format valid code")

    dash_error_format("NOT_REGISTERED" "mystery" _fmt_bad)
    _dash_assert_contains("${_fmt_bad}" "[INVALID_ERROR_CODE]" "format invalid code")

    dash_error_set("MISSING_REQUIRED_FILE" "missing x" _ec1 _em1)
    _dash_assert_eq("${_ec1}" "MISSING_REQUIRED_FILE" "set valid code")
    _dash_assert_eq("${_em1}" "[MISSING_REQUIRED_FILE] missing x" "set valid msg")

    dash_error_set("BOGUS_CODE" "bad enum" _ec2 _em2)
    _dash_assert_eq("${_ec2}" "INVALID_ERROR_CODE" "set invalid code fallback")
    _dash_assert_contains("${_em2}" "[INVALID_ERROR_CODE]" "set invalid msg fallback")

    dash_error_clear(_ec2 _em2)
    _dash_assert_eq("${_ec2}" "OK" "clear resets code")
    _dash_assert_eq("${_em2}" "" "clear resets msg")

    dash_error_raise_if_failed("OK" "")

    set(_subproc_cmd
        "${CMAKE_COMMAND}"
        "-DDASH_TEST_TRIGGER_FATAL=1"
    )
    if(DEFINED DASH_TRACE_SUBPROC_FILE AND NOT "${DASH_TRACE_SUBPROC_FILE}" STREQUAL "")
        list(APPEND _subproc_cmd
            "--trace-expand"
            "--trace-format=json-v1"
            "--trace-redirect=${DASH_TRACE_SUBPROC_FILE}"
        )
    endif()
    list(APPEND _subproc_cmd -P "${CMAKE_CURRENT_LIST_FILE}")
    execute_process(
        COMMAND ${_subproc_cmd}
        RESULT_VARIABLE _fatal_rc
        OUTPUT_QUIET
        ERROR_VARIABLE _fatal_err
    )
    if(_fatal_rc EQUAL 0)
        message(FATAL_ERROR "Expected dash_error_raise_if_failed subprocess to fail")
    endif()
    _dash_assert_contains("${_fatal_err}" "[TOKEN_PARSE_ERROR] deliberate fatal test" "fatal raise stderr")

    # 2. dash_tables_write_if_changed & _dash_tables_read_raw_file
    set(_wt_file "${_tmp_root}/nested/file.txt")
    dash_tables_write_if_changed("${_wt_file}" "alpha\n" _w_first)
    _dash_assert_eq("${_w_first}" "TRUE" "initial write")
    dash_tables_write_if_changed("${_wt_file}" "alpha\n" _w_same)
    _dash_assert_eq("${_w_same}" "FALSE" "idempotent skip")
    dash_tables_write_if_changed("${_wt_file}" "beta\n" _w_mod)
    _dash_assert_eq("${_w_mod}" "TRUE" "modified write")

    _dash_tables_read_raw_file("${_wt_file}" _read_beta _rec _rem_msg)
    _dash_assert_eq("${_rec}" "OK" "read existing file code")
    _dash_assert_eq("${_read_beta}" "beta\n" "read existing file content")

    _dash_tables_read_raw_file("${_tmp_root}/no_such_file.txt" _read_none _rec_miss _rem_miss)
    _dash_assert_eq("${_rec_miss}" "MISSING_REQUIRED_FILE" "read missing file")

    _dash_tables_read_raw_file("${_tmp_root}/nested" _read_dir _rec_dir _rem_dir)
    _dash_assert_eq("${_rec_dir}" "MISSING_REQUIRED_FILE" "read directory rejected")

    # 3. dash_tables_render_config_h across Windows, DOS, and POSIX profiles
    dash_tables_render_config_h("Windows" _win_cfg)
    _dash_assert_contains("${_win_cfg}" "#define JOBS 1" "win JOBS=1")
    _dash_assert_contains("${_win_cfg}" "#define HAVE_F_DUPFD_CLOEXEC 0" "win dupfd=0")
    _dash_assert_contains("${_win_cfg}" "#define _PATH_BSHELL \"dash.exe\"" "win bshell")
    _dash_assert_not_contains("${_win_cfg}" "#pragma" "win no pragma")

    dash_tables_render_config_h("DOS" _dos_cfg)
    _dash_assert_contains("${_dos_cfg}" "#define JOBS 0" "dos JOBS=0")
    _dash_assert_contains("${_dos_cfg}" "#define HAVE_F_DUPFD_CLOEXEC 0" "dos dupfd=0")

    dash_tables_render_config_h("Darwin" _posix_cfg)
    _dash_assert_contains("${_posix_cfg}" "#define JOBS 1" "posix JOBS=1")
    _dash_assert_contains("${_posix_cfg}" "#define HAVE_F_DUPFD_CLOEXEC 1" "posix dupfd=1")
    _dash_assert_contains("${_posix_cfg}" "#define _PATH_BSHELL \"/bin/sh\"" "posix bshell")

    # 4. dash_tables_render_tokens valid (including blank header line, CRLF, and non-newline EOF) + error paths
    set(_sample_mktokens
        "#!/bin/sh -\r\n\ncat > \"\${TMPDIR}\"/ka\$\$ <<\\!\r\nTEOF\t1\tend of file\r\nTSEMI\t0\t\";\"\nTNOT\t0\t\"!\"\nTFI\t1\t\"fi\"\n!"
    )
    dash_tables_render_tokens("${_sample_mktokens}" _tok_h _tok_vars_h _tek _tem)
    _dash_assert_eq("${_tek}" "OK" "valid mktokens")
    _dash_assert_eq(
        "${_tok_h}"
        "#define TEOF 0\n#define TSEMI 1\n#define TNOT 2\n#define TFI 3\n"
        "token.h exact"
    )
    _dash_assert_contains("${_tok_vars_h}" "#define KWDOFFSET 2" "KWDOFFSET 2")
    _dash_assert_contains("${_tok_vars_h}" "\t\"\\\";\\\"\",\n" "escaped quote semi")
    _dash_assert_contains("${_tok_vars_h}" "\t\"!\",\n\t\"fi\"\n};" "keywords array")

    dash_tables_render_tokens("cat <<\\!\nbad_row\n!\n" _th _tv _tek _tem)
    _dash_assert_eq("${_tek}" "TOKEN_PARSE_ERROR" "bad mktokens row")

    dash_tables_render_tokens("cat <<\\!\nTEOF\t1\tend of file\n!\n" _th _tv _tek _tem)
    _dash_assert_eq("${_tek}" "TOKEN_PARSE_ERROR" "missing TNOT")

    dash_tables_render_tokens("#!/bin/sh\necho no table\n" _th _tv _tek _tem)
    _dash_assert_eq("${_tek}" "TOKEN_PARSE_ERROR" "missing heredoc")

    dash_tables_render_tokens("cat <<\\!\nTNOT\t0\t\"!\"\n" _th _tv _tek _tem)
    _dash_assert_eq("${_tek}" "TOKEN_PARSE_ERROR" "unterminated heredoc")

    # 5. dash_tables_render_builtins valid (Windows + DOS + inactive branches) and all error paths
    set(_sample_bdef_in "")
    string(APPEND _sample_bdef_in
        "/* block comment */\n"
        "#ifndef JOBS\n"
        "#define JOBS 1\n"
        "#endif\n"
        "#ifndef EXTRA_UNDEF\n"
        "#define EXTRA_UNDEF 2\n"
        "#endif\n\n"
        "#if JOBS\n"
        "bgcmd\t\t-u bg\n"
        "#endif\n\n"
        "#ifndef SMALL\n"
        "histcmd\t\t-u fc\n"
        "#endif\n\n"
        "#ifdef NO_SUCH_FEATURE\n"
        "nevercmd\tnever\n"
        "#endif\n\n"
        "evalcmd\t\t-ns eval\n"
        "exportcmd\t-as export -as readonly\n"
        "echocmd\t\techo\n"
        "#ifdef HAVE_GETRLIMIT\r\n"
        "ulimitcmd\t-u ulimit\n"
        "#endif\n"
        "testcmd\t\ttest ["
    )
    dash_tables_render_builtins("${_sample_bdef_in}" TRUE _bdef_w _bc_w _bh_w _bek _bem)
    _dash_assert_eq("${_bek}" "OK" "builtins JOBS=TRUE")
    _dash_assert_contains("${_bdef_w}" "bgcmd" "bgcmd active")
    _dash_assert_not_contains("${_bdef_w}" "histcmd" "histcmd excluded by SMALL")
    _dash_assert_not_contains("${_bdef_w}" "nevercmd" "nevercmd excluded by ifdef")
    _dash_assert_contains("${_bc_w}" "\t{ \"[\", testcmd, 0 },\n" "bracket sorted first")
    _dash_assert_contains("${_bc_w}" "\t{ \"eval\", NULL, 3 },\n" "eval -ns mask 3")
    _dash_assert_contains("${_bc_w}" "\t{ \"export\", exportcmd, 7 },\n" "export -as mask 7")
    _dash_assert_contains("${_bh_w}" "#define NUMBUILTINS 8" "NUMBUILTINS 8")

    dash_tables_render_builtins("${_sample_bdef_in}\n" FALSE _bdef_d _bc_d _bh_d _bek _bem)
    _dash_assert_eq("${_bek}" "OK" "builtins JOBS=FALSE")
    _dash_assert_not_contains("${_bdef_d}" "bgcmd" "bgcmd inactive on DOS")
    _dash_assert_contains("${_bh_d}" "#define NUMBUILTINS 7" "NUMBUILTINS 7")

    dash_tables_render_builtins("#endif\nechocmd echo\n" TRUE _d _c _h _bek _bem)
    _dash_assert_eq("${_bek}" "BUILTINS_PARSE_ERROR" "unmatched #endif")

    dash_tables_render_builtins("#pragma once\nechocmd echo\n" TRUE _d _c _h _bek _bem)
    _dash_assert_eq("${_bek}" "BUILTINS_PARSE_ERROR" "unsupported #pragma")

    dash_tables_render_builtins("#\nechocmd echo\n" TRUE _d _c _h _bek _bem)
    _dash_assert_eq("${_bek}" "BUILTINS_PARSE_ERROR" "empty # directive")

    dash_tables_render_builtins("onlyfunc\n" TRUE _d _c _h _bek _bem)
    _dash_assert_eq("${_bek}" "BUILTINS_PARSE_ERROR" "single token row")

    dash_tables_render_builtins("echocmd -u\n" TRUE _d _c _h _bek _bem)
    _dash_assert_eq("${_bek}" "BUILTINS_PARSE_ERROR" "trailing flag without cmd")

    dash_tables_render_builtins("#ifdef JOBS\nechocmd echo\n" TRUE _d _c _h _bek _bem)
    _dash_assert_eq("${_bek}" "BUILTINS_PARSE_ERROR" "unclosed #ifdef")

    dash_tables_render_builtins("/* unterminated\nechocmd echo\n" TRUE _d _c _h _bek _bem)
    _dash_assert_eq("${_bek}" "BUILTINS_PARSE_ERROR" "unterminated block comment")

    # 6. dash_tables_render_host_cmakelists optional include combinations
    dash_tables_render_host_cmakelists(
        "${_tmp_root}/dash"
        "${_tmp_root}/gen"
        "${_tmp_root}/dash/src/mkinit.c"
        "${_tmp_root}/mksyn_inc"
        ""
        ""
        "Darwin"
        _hc_darwin
    )
    _dash_assert_not_contains("${_hc_darwin}" "target_include_directories(mksignames BEFORE" "darwin no mksig inc")
    _dash_assert_not_contains("${_hc_darwin}" "target_include_directories(mkinit BEFORE" "darwin no mkinit inc")
    _dash_assert_not_contains("${_hc_darwin}" "AUTO_WIN_MSVC_TARGET_CONSTANTS_ONLY=1" "darwin no target consts")

    dash_tables_render_host_cmakelists(
        "${_tmp_root}/dash"
        "${_tmp_root}/gen"
        "${_tmp_root}/dash/src/mkinit.c"
        "${_tmp_root}/mksyn_inc"
        "${_tmp_root}/posix_inc"
        ""
        "Linux"
        _hc_linux
    )
    _dash_assert_contains("${_hc_linux}" "target_include_directories(mksignames BEFORE" "linux mksig inc")
    _dash_assert_not_contains("${_hc_linux}" "AUTO_WIN_MSVC_TARGET_CONSTANTS_ONLY=1" "linux no target consts")

    dash_tables_render_host_cmakelists(
        "${_tmp_root}/dash"
        "${_tmp_root}/gen"
        "${_tmp_root}/host/mkinit_host.c"
        "${_tmp_root}/mksyn_inc"
        "${_tmp_root}/posix_inc"
        "${_tmp_root}/posix_inc"
        "Windows"
        _hc_win
    )
    _dash_assert_contains("${_hc_win}" "target_include_directories(mksignames BEFORE" "win mksig inc")
    _dash_assert_contains("${_hc_win}" "target_include_directories(mkinit BEFORE" "win mkinit inc")
    _dash_assert_contains("${_hc_win}" "AUTO_WIN_MSVC_TARGET_CONSTANTS_ONLY=1" "win target consts")

    # 7. dash_tables_generate_all end-to-end (missing files, parse errors, Windows & DOS success)
    set(_fake_dash "${_tmp_root}/fake_dash")
    set(_gen_out "${_tmp_root}/gen_out")
    set(_ht_out "${_tmp_root}/ht_out")
    set(_mksyn_out "${_tmp_root}/mksyn_out")

    dash_tables_generate_all(
        "${_fake_dash}" "${_gen_out}" "${_ht_out}" "Windows"
        "${_fake_dash}/src/mkinit.c" "${_mksyn_out}" "" "" _ga_ec _ga_em
    )
    _dash_assert_eq("${_ga_ec}" "MISSING_REQUIRED_FILE" "generate_all missing mktokens")

    dash_tables_write_if_changed("${_fake_dash}/src/mktokens" "bad_mktokens\n" _w_tmp)
    dash_tables_generate_all(
        "${_fake_dash}" "${_gen_out}" "${_ht_out}" "Windows"
        "${_fake_dash}/src/mkinit.c" "${_mksyn_out}" "" "" _ga_ec _ga_em
    )
    _dash_assert_eq("${_ga_ec}" "MISSING_REQUIRED_FILE" "generate_all missing builtins.def.in")

    dash_tables_write_if_changed("${_fake_dash}/src/builtins.def.in" "onlyfunc\n" _w_tmp)
    dash_tables_generate_all(
        "${_fake_dash}" "${_gen_out}" "${_ht_out}" "Windows"
        "${_fake_dash}/src/mkinit.c" "${_mksyn_out}" "" "" _ga_ec _ga_em
    )
    _dash_assert_eq("${_ga_ec}" "TOKEN_PARSE_ERROR" "generate_all malformed mktokens")

    dash_tables_write_if_changed("${_fake_dash}/src/mktokens" "${_sample_mktokens}\n" _w_tmp)
    dash_tables_generate_all(
        "${_fake_dash}" "${_gen_out}" "${_ht_out}" "Windows"
        "${_fake_dash}/src/mkinit.c" "${_mksyn_out}" "" "" _ga_ec _ga_em
    )
    _dash_assert_eq("${_ga_ec}" "BUILTINS_PARSE_ERROR" "generate_all malformed builtins.def.in")

    dash_tables_write_if_changed("${_fake_dash}/src/builtins.def.in" "${_sample_bdef_in}\n" _w_tmp)
    dash_tables_generate_all(
        "${_fake_dash}" "${_gen_out}" "${_ht_out}" "Windows"
        "${_fake_dash}/src/mkinit.c" "${_mksyn_out}" "${_tmp_root}/pinc" "${_tmp_root}/pinc"
        _ga_ec _ga_em
    )
    _dash_assert_eq("${_ga_ec}" "OK" "generate_all Windows success")

    dash_tables_generate_all(
        "${_fake_dash}" "${_gen_out}" "${_ht_out}" "DOS"
        "${_fake_dash}/src/mkinit.c" "${_mksyn_out}" "" ""
        _ga_ec _ga_em
    )
    _dash_assert_eq("${_ga_ec}" "OK" "generate_all DOS success")

    foreach(_expected_f config.h token.h token_vars.h builtins.def builtins.c builtins.h)
        if(NOT EXISTS "${_gen_out}/${_expected_f}")
            message(FATAL_ERROR "Missing expected generated file ${_gen_out}/${_expected_f}")
        endif()
    endforeach()
    if(NOT EXISTS "${_ht_out}/CMakeLists.txt")
        message(FATAL_ERROR "Missing expected host CMakeLists.txt at ${_ht_out}/CMakeLists.txt")
    endif()

    file(REMOVE_RECURSE "${_tmp_root}")
endfunction()

set(_DASH_TEST_TMP_DIR "${CMAKE_CURRENT_BINARY_DIR}/_dash_cmake_tables_unit_tmp")
dash_run_all_cmake_table_tests("${_DASH_TEST_TMP_DIR}")
message(STATUS "All DashErrors.cmake and GenerateDashTables.cmake unit tests passed.")
