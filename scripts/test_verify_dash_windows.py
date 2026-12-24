"""Unit tests for ``scripts.verify_dash_windows`` achieving 100% line and branch coverage."""

from __future__ import annotations

import runpy
import sys
from pathlib import Path

import pytest

from scripts.verify_dash_windows import (
    AuditReport,
    DashWindowsError,
    DashWindowsErrorCode,
    audit_repository,
    iter_repo_files,
    main,
    parse_cmake_structural_targets,
    verify_cmake_errors_and_tables,
    verify_cmake_function_docs,
    verify_cmake_table_coverage,
    verify_cmakelists,
    verify_generate_dash_headers,
    verify_hygiene_and_c_policy,
    verify_workflow,
)

REPO_ROOT: Path = Path(__file__).resolve().parent.parent


def _render_cmakelists_fixture(
    *,
    with_master_tag: bool = True,
    with_exclude_from_all: bool = True,
    with_configure_header: bool = True,
    pinned_sha_prefix: str = "",
) -> str:
    """Render a synthetic ``CMakeLists.txt`` fixture for auditor unit tests.

    Args:
        with_master_tag: Include ``set(AUTO_WIN_MSVC_GIT_TAG "master")``.
        with_exclude_from_all: Include ``EXCLUDE_FROM_ALL`` on ``FetchContent_Declare``.
        with_configure_header: Include ``auto-win-msvc-configure.h`` force-include options.
        pinned_sha_prefix: Optional pinned SHA declaration line prepended to output.

    Returns:
        Synthetic ``CMakeLists.txt`` text.
    """
    parts: list[str] = ["#[===[.rst:\ndash-windows\n------------\n#]===]\n"]
    if pinned_sha_prefix:
        parts.append(pinned_sha_prefix)
    if with_master_tag:
        parts.append('set(AUTO_WIN_MSVC_GIT_TAG "master")\n')
    excl = "    EXCLUDE_FROM_ALL\n" if with_exclude_from_all else ""
    cfg_inc = (
        "/FIauto-win-msvc-configure.h -fi=auto-win-msvc-configure.h "
        "-include auto-win-msvc-configure.h "
        if with_configure_header
        else ""
    )
    parts.append(
        "FetchContent_Declare(\n"
        "    auto_win_msvc\n"
        "    GIT_REPOSITORY https://github.com/SamuelMarks/auto-win-msvc.git\n"
        "    GIT_TAG ${AUTO_WIN_MSVC_GIT_TAG}\n"
        f"{excl}"
        ")\n"
        "auto_win_msvc_transform_sources(SOURCES foo.c)\n"
        f"target_compile_options(dash PRIVATE {cfg_inc}/W4 /WX)\n"
        "target_link_libraries(dash PRIVATE auto-win-msvc)\n"
    )
    return "".join(parts)


def _render_workflow_fixture(*, ref_value: str = "master", with_cmd_guard: bool = True) -> str:
    """Render a synthetic ``.github/workflows/release.yml`` fixture.

    Args:
        ref_value: Git ref passed to ``SamuelMarks/auto-win-msvc`` checkout.
        with_cmd_guard: Append `` || exit /b 1`` guards to ``cmd.exe`` commands.

    Returns:
        Synthetic workflow YAML text.
    """
    guard = " || exit /b 1" if with_cmd_guard else ""
    return (
        "repository: SamuelMarks/auto-win-msvc\n"
        f"ref: {ref_value}\n"
        f"ctest --test-dir build -C Release --output-on-failure{guard}\n"
        f"cpack -C Release -G ZIP{guard}\n"
        f"cpack -C Release -G NSIS{guard}\n"
    )


def _render_errors_cmake_fixture(*, with_enum: bool = True) -> str:
    """Render a synthetic ``cmake/DashErrors.cmake`` fixture.

    Args:
        with_enum: Include ``set(DASH_WINDOWS_ERROR_CODES ...)``.

    Returns:
        Synthetic ``DashErrors.cmake`` text.
    """
    body = 'set(DASH_WINDOWS_ERROR_CODES "OK")\n' if with_enum else "set(OTHER_VAR 1)\n"
    return f"#[===[.rst:\nDashErrors\n----------\n#]===]\n{body}"


def _render_tables_cmake_fixture(
    *,
    with_mkinit_guard: bool = True,
    with_target_constants_guard: bool = True,
) -> str:
    """Render a synthetic ``cmake/GenerateDashTables.cmake`` fixture.

    Args:
        with_mkinit_guard: Include ``AUTO_WIN_MSVC_NO_FUNCTION_MACROS=1`` on ``mkinit``.
        with_target_constants_guard: Include ``AUTO_WIN_MSVC_TARGET_CONSTANTS_ONLY=1``.

    Returns:
        Synthetic ``GenerateDashTables.cmake`` text.
    """
    mkinit_line = (
        "target_compile_definitions(mkinit PRIVATE BSD=1 AUTO_WIN_MSVC_NO_FUNCTION_MACROS=1)\n"
        if with_mkinit_guard
        else "target_compile_definitions(mkinit PRIVATE BSD=1)\n"
    )
    sig_const = " AUTO_WIN_MSVC_TARGET_CONSTANTS_ONLY=1" if with_target_constants_guard else ""
    return (
        "#[===[.rst:\nGenerateDashTables\n------------------\n#]===]\n"
        "# target_compile_definitions(mknodes PRIVATE BSD=1 AUTO_WIN_MSVC_NO_FUNCTION_MACROS=1)\n"
        "# target_compile_definitions(mksyntax PRIVATE BSD=1 AUTO_WIN_MSVC_NO_FUNCTION_MACROS=1)\n"
        "# target_compile_definitions("
        f"mksignames PRIVATE BSD=1 AUTO_WIN_MSVC_NO_FUNCTION_MACROS=1{sig_const})\n"
        f"# {mkinit_line}"
    )


def _render_headers_module_fixture(
    *,
    with_prerename_remove: bool = True,
    with_documented_arg: bool = True,
) -> str:
    """Render a synthetic ``cmake/GenerateDashHeaders.cmake`` fixture.

    Args:
        with_prerename_remove: Include ``file(REMOVE ...)`` before ``mkinit``.
        with_documented_arg: Document ``_arg1`` inside the RST command block.

    Returns:
        Synthetic CMake module text.
    """
    arg_doc = "    ``_arg1``\n      Documented parameter.\n" if with_documented_arg else ""
    rm_stmt = (
        '    file(REMOVE "${DASH_GEN_GENERATED_DIR}/init.c" '
        '"${DASH_GEN_GENERATED_DIR}/init.c.new")\n'
        if with_prerename_remove
        else "    # missing remove\n"
    )
    return (
        "#[=======================================================================[.rst:\n"
        ".. command:: _helper_with_arg\n\n"
        "  Arguments:\n"
        f"{arg_doc}\n"
        ".. command:: dash_windows_generate_headers\n"
        "#]=======================================================================]\n"
        "function(_helper_with_arg _arg1)\n"
        "endfunction()\n\n"
        "function(dash_windows_generate_headers)\n"
        f"{rm_stmt}"
        "endfunction()\n"
    )


def _write_minimal_valid_repo(root: Path) -> None:
    """Populate ``root`` with a minimal valid dash-windows repository layout.

    Args:
        root: Temporary directory path to populate.
    """
    (root / "tests").mkdir(parents=True, exist_ok=True)
    (root / "tests" / "dash_test_harness.h").write_text("/* harness */\n", encoding="utf-8")
    (root / "tests" / "dash_test_main.c").write_text("/* main */\n", encoding="utf-8")
    (root / ".pre-commit-config.yaml").write_text(
        "entry: '(git\\s+apply|PATCH_COMMAND)'\n",
        encoding="utf-8",
    )
    (root / "CMakeLists.txt").write_text(_render_cmakelists_fixture(), encoding="utf-8")
    (root / ".github" / "workflows").mkdir(parents=True, exist_ok=True)
    (root / ".github" / "workflows" / "release.yml").write_text(
        _render_workflow_fixture(),
        encoding="utf-8",
    )
    (root / "cmake").mkdir(parents=True, exist_ok=True)
    (root / "cmake" / "DashErrors.cmake").write_text(
        _render_errors_cmake_fixture(),
        encoding="utf-8",
    )
    (root / "cmake" / "GenerateDashTables.cmake").write_text(
        _render_tables_cmake_fixture(),
        encoding="utf-8",
    )
    (root / "cmake" / "GenerateDashHeaders.cmake").write_text(
        _render_headers_module_fixture(),
        encoding="utf-8",
    )


def test_real_repository_passes_audit() -> None:
    """Verify that the live dash-windows repository passes every invariant + 100% CMake coverage."""
    report: AuditReport = audit_repository(REPO_ROOT)
    assert report.repo_root == REPO_ROOT
    assert report.checked_files >= 10
    assert report.documented_cmake_functions == 22

    report_skip_cov: AuditReport = audit_repository(REPO_ROOT, check_cmake_coverage=False)
    assert report_skip_cov.documented_cmake_functions == report.documented_cmake_functions


def test_iter_repo_files_filters_ignored_trees(tmp_path: Path) -> None:
    """Verify ``iter_repo_files`` skips build, scratch, cache, coverage, and VCS directories.

    Args:
        tmp_path: Pytest temporary directory fixture.
    """
    _write_minimal_valid_repo(tmp_path)
    (tmp_path / ".git").mkdir()
    (tmp_path / ".git" / "config").write_text("x\n", encoding="utf-8")
    (tmp_path / "build_release").mkdir()
    (tmp_path / "build_release" / "foo.o").write_text("x\n", encoding="utf-8")
    (tmp_path / "_dash_cmake_tables_unit_tmp").mkdir()
    (tmp_path / "_dash_cmake_tables_unit_tmp" / "tmp.txt").write_text("x\n", encoding="utf-8")
    (tmp_path / "scripts" / "__pycache__").mkdir(parents=True)
    (tmp_path / "scripts" / "__pycache__" / "mod.pyc").write_text("x\n", encoding="utf-8")
    (tmp_path / ".coverage.1").write_text("x\n", encoding="utf-8")

    rel_paths = [p.as_posix() for p in iter_repo_files(tmp_path)]
    assert "CMakeLists.txt" in rel_paths
    assert ".git/config" not in rel_paths
    assert "build_release/foo.o" not in rel_paths
    assert "_dash_cmake_tables_unit_tmp/tmp.txt" not in rel_paths
    assert "scripts/__pycache__/mod.pyc" not in rel_paths
    assert ".coverage.1" not in rel_paths


def test_hygiene_rejects_patch_c_file_patch_cmd_and_string_replace(tmp_path: Path) -> None:
    """Verify hygiene checks catch patches, C files, undoc CMake, and CMake/Python replace.

    Args:
        tmp_path: Pytest temporary directory fixture.
    """
    _write_minimal_valid_repo(tmp_path)

    patch_file = tmp_path / "legacy.patch"
    patch_file.write_text("--- a\n+++ b\n", encoding="utf-8")
    with pytest.raises(DashWindowsError) as exc_patch:
        verify_hygiene_and_c_policy(tmp_path, iter_repo_files(tmp_path))
    assert exc_patch.value.code is DashWindowsErrorCode.FORBIDDEN_PATCH_FILE
    patch_file.unlink()

    extra_c = tmp_path / "shim.c"
    extra_c.write_text("int x;\n", encoding="utf-8")
    with pytest.raises(DashWindowsError) as exc_c:
        verify_hygiene_and_c_policy(tmp_path, iter_repo_files(tmp_path))
    assert exc_c.value.code is DashWindowsErrorCode.FORBIDDEN_C_SOURCE_FILE
    extra_c.unlink()

    notes = tmp_path / "notes.txt"
    notes.write_text("PATCH_COMMAND git apply foo\n", encoding="utf-8")
    with pytest.raises(DashWindowsError) as exc_cmd:
        verify_hygiene_and_c_policy(tmp_path, iter_repo_files(tmp_path))
    assert exc_cmd.value.code is DashWindowsErrorCode.FORBIDDEN_PATCH_COMMAND
    notes.unlink()

    undoc_cmake = tmp_path / "cmake" / "Undoc.cmake"
    undoc_cmake.write_text("set(FOO 1)\n", encoding="utf-8")
    with pytest.raises(DashWindowsError) as exc_undoc_mod:
        verify_hygiene_and_c_policy(tmp_path, iter_repo_files(tmp_path))
    assert exc_undoc_mod.value.code is DashWindowsErrorCode.UNDOCUMENTED_CMAKE_MODULE
    undoc_cmake.unlink()

    rst_hdr = "#[===[.rst:\nBad\n---\n#]===]\n"
    bad_cmake = tmp_path / "cmake" / "BadReplace.cmake"
    bad_cmake.write_text(f'{rst_hdr}string(REPLACE "a" "b" _out "${{_in}}")\n', encoding="utf-8")
    with pytest.raises(DashWindowsError) as exc_replace:
        verify_hygiene_and_c_policy(tmp_path, iter_repo_files(tmp_path))
    assert exc_replace.value.code is DashWindowsErrorCode.FORBIDDEN_CMAKE_STRING_FILE_REPLACE
    bad_cmake.unlink()

    bad_append = tmp_path / "cmake" / "BadAppend.cmake"
    bad_append.write_text(f'{rst_hdr}file(APPEND "nodes.h" "#define x 1")\n', encoding="utf-8")
    with pytest.raises(DashWindowsError) as exc_append:
        verify_hygiene_and_c_policy(tmp_path, iter_repo_files(tmp_path))
    assert exc_append.value.code is DashWindowsErrorCode.FORBIDDEN_CMAKE_STRING_FILE_REPLACE
    bad_append.unlink()

    bad_polyfill = tmp_path / "cmake" / "BadPolyfill.cmake"
    bad_polyfill.write_text(
        f"{rst_hdr}target_compile_options(dash PRIVATE /wd4047)\n",
        encoding="utf-8",
    )
    with pytest.raises(DashWindowsError) as exc_poly:
        verify_hygiene_and_c_policy(tmp_path, iter_repo_files(tmp_path))
    assert exc_poly.value.code is DashWindowsErrorCode.FORBIDDEN_INLINE_C_POLYFILL
    bad_polyfill.unlink()

    bad_py = tmp_path / "scripts" / "bad_rewrite.py"
    (tmp_path / "scripts").mkdir(parents=True, exist_ok=True)
    method_name = "rep" + "lace"
    bad_py.write_text(f"val = 'x'.{method_name}('x', 'y')\n", encoding="utf-8")
    with pytest.raises(DashWindowsError) as exc_py_rep:
        verify_hygiene_and_c_policy(tmp_path, iter_repo_files(tmp_path))
    assert exc_py_rep.value.code is DashWindowsErrorCode.FORBIDDEN_PYTHON_STRING_REPLACE
    bad_py.unlink()


def test_verify_cmakelists_error_branches(tmp_path: Path) -> None:
    """Verify ``verify_cmakelists`` rejects missing, pinned, and non-delegated files.

    Args:
        tmp_path: Pytest temporary directory fixture.
    """
    missing = tmp_path / "CMakeLists.txt"
    with pytest.raises(DashWindowsError) as exc_missing:
        verify_cmakelists(missing)
    assert exc_missing.value.code is DashWindowsErrorCode.MISSING_REQUIRED_FILE

    _write_minimal_valid_repo(tmp_path)

    missing.write_text(
        _render_cmakelists_fixture(
            pinned_sha_prefix=(
                'set(AUTO_WIN_MSVC_CERTIFIED_TAG "7c663269c7d511fc4a0f3e33bd6a20d6fde66a55")\n'
            ),
        ),
        encoding="utf-8",
    )
    with pytest.raises(DashWindowsError) as exc_sha:
        verify_cmakelists(missing)
    assert exc_sha.value.code is DashWindowsErrorCode.PINNED_AUTO_WIN_MSVC

    missing.write_text(
        _render_cmakelists_fixture(with_master_tag=False),
        encoding="utf-8",
    )
    with pytest.raises(DashWindowsError) as exc_tag:
        verify_cmakelists(missing)
    assert exc_tag.value.code is DashWindowsErrorCode.PINNED_AUTO_WIN_MSVC

    missing.write_text(
        _render_cmakelists_fixture(with_exclude_from_all=False),
        encoding="utf-8",
    )
    with pytest.raises(DashWindowsError) as exc_excl:
        verify_cmakelists(missing)
    assert exc_excl.value.code is DashWindowsErrorCode.MISSING_EXCLUDE_FROM_ALL

    missing.write_text(
        _render_cmakelists_fixture(with_configure_header=False),
        encoding="utf-8",
    )
    with pytest.raises(DashWindowsError) as exc_deleg:
        verify_cmakelists(missing)
    assert exc_deleg.value.code is DashWindowsErrorCode.MISSING_AUTO_WIN_MSVC_DELEGATION


def test_verify_workflow_error_branches(tmp_path: Path) -> None:
    """Verify ``verify_workflow`` rejects missing, pinned, and unguarded workflows.

    Args:
        tmp_path: Pytest temporary directory fixture.
    """
    wf = tmp_path / ".github" / "workflows" / "release.yml"
    with pytest.raises(DashWindowsError) as exc_missing:
        verify_workflow(wf)
    assert exc_missing.value.code is DashWindowsErrorCode.MISSING_REQUIRED_FILE

    _write_minimal_valid_repo(tmp_path)

    wf.write_text(
        _render_workflow_fixture(ref_value="7c663269c7d511fc4a0f3e33bd6a20d6fde66a55"),
        encoding="utf-8",
    )
    with pytest.raises(DashWindowsError) as exc_pin:
        verify_workflow(wf)
    assert exc_pin.value.code is DashWindowsErrorCode.PINNED_AUTO_WIN_MSVC

    wf.write_text(_render_workflow_fixture(with_cmd_guard=False), encoding="utf-8")
    with pytest.raises(DashWindowsError) as exc_guard:
        verify_workflow(wf)
    assert exc_guard.value.code is DashWindowsErrorCode.WORKFLOW_CMD_ERROR_PROPAGATION


def test_verify_cmake_errors_and_tables_error_branches(tmp_path: Path) -> None:
    """Verify ``verify_cmake_errors_and_tables`` catches missing files, enum, and macro leaks.

    Args:
        tmp_path: Pytest temporary directory fixture.
    """
    err_mod = tmp_path / "cmake" / "DashErrors.cmake"
    tbl_mod = tmp_path / "cmake" / "GenerateDashTables.cmake"

    with pytest.raises(DashWindowsError) as exc_no_err:
        verify_cmake_errors_and_tables(err_mod, tbl_mod)
    assert exc_no_err.value.code is DashWindowsErrorCode.MISSING_REQUIRED_FILE

    (tmp_path / "cmake").mkdir(parents=True, exist_ok=True)
    err_mod.write_text(_render_errors_cmake_fixture(with_enum=False), encoding="utf-8")
    with pytest.raises(DashWindowsError) as exc_no_enum:
        verify_cmake_errors_and_tables(err_mod, tbl_mod)
    assert exc_no_enum.value.code is DashWindowsErrorCode.MISSING_CMAKE_ERROR_ENUM

    err_mod.write_text(_render_errors_cmake_fixture(with_enum=True), encoding="utf-8")
    with pytest.raises(DashWindowsError) as exc_no_tbl:
        verify_cmake_errors_and_tables(err_mod, tbl_mod)
    assert exc_no_tbl.value.code is DashWindowsErrorCode.MISSING_REQUIRED_FILE

    tbl_mod.write_text(
        _render_tables_cmake_fixture() + "# #pragma warning(disable: 4047)\n",
        encoding="utf-8",
    )
    with pytest.raises(DashWindowsError) as exc_poly:
        verify_cmake_errors_and_tables(err_mod, tbl_mod)
    assert exc_poly.value.code is DashWindowsErrorCode.FORBIDDEN_INLINE_C_POLYFILL

    tbl_mod.write_text(_render_tables_cmake_fixture(with_mkinit_guard=False), encoding="utf-8")
    with pytest.raises(DashWindowsError) as exc_macro:
        verify_cmake_errors_and_tables(err_mod, tbl_mod)
    assert exc_macro.value.code is DashWindowsErrorCode.HOST_BOOTSTRAP_MACRO_LEAK

    tbl_mod.write_text(
        _render_tables_cmake_fixture(with_target_constants_guard=False),
        encoding="utf-8",
    )
    with pytest.raises(DashWindowsError) as exc_sig_const:
        verify_cmake_errors_and_tables(err_mod, tbl_mod)
    assert exc_sig_const.value.code is DashWindowsErrorCode.HOST_BOOTSTRAP_MACRO_LEAK


def test_verify_generate_dash_headers_and_function_doc_errors(tmp_path: Path) -> None:
    """Verify ``verify_generate_dash_headers`` and ``verify_cmake_function_docs`` error paths.

    Args:
        tmp_path: Pytest temporary directory fixture.
    """
    mod = tmp_path / "cmake" / "GenerateDashHeaders.cmake"
    with pytest.raises(DashWindowsError) as exc_missing:
        verify_generate_dash_headers(mod)
    assert exc_missing.value.code is DashWindowsErrorCode.MISSING_REQUIRED_FILE

    _write_minimal_valid_repo(tmp_path)

    mod.write_text(
        _render_headers_module_fixture(with_prerename_remove=False),
        encoding="utf-8",
    )
    with pytest.raises(DashWindowsError) as exc_clean:
        verify_generate_dash_headers(mod)
    assert exc_clean.value.code is DashWindowsErrorCode.MISSING_MKINIT_PRERENAME_CLEAN

    undoc_fn_text = _render_headers_module_fixture() + "\nfunction(_undoc_fn)\nendfunction()\n"
    with pytest.raises(DashWindowsError) as exc_undoc_fn:
        verify_cmake_function_docs(mod, undoc_fn_text)
    assert exc_undoc_fn.value.code is DashWindowsErrorCode.UNDOCUMENTED_CMAKE_FUNCTION

    undoc_arg_text = _render_headers_module_fixture(with_documented_arg=False)
    with pytest.raises(DashWindowsError) as exc_undoc_arg:
        verify_cmake_function_docs(mod, undoc_arg_text)
    assert exc_undoc_arg.value.code is DashWindowsErrorCode.UNDOCUMENTED_CMAKE_FUNCTION


def test_cmake_structural_parser_and_coverage_error_branches(tmp_path: Path) -> None:
    """Verify ``parse_cmake_structural_targets`` edge tokens and ``verify_cmake_table_coverage``.

    Args:
        tmp_path: Pytest temporary directory fixture.
    """
    missing_script = tmp_path / "NoSuchTest.cmake"
    with pytest.raises(DashWindowsError) as exc_miss:
        verify_cmake_table_coverage(missing_script, ())
    assert exc_miss.value.code is DashWindowsErrorCode.MISSING_REQUIRED_FILE

    failing_script = tmp_path / "FailTest.cmake"
    failing_script.write_text('message(FATAL_ERROR "boom")\n', encoding="utf-8")
    with pytest.raises(DashWindowsError) as exc_fail:
        verify_cmake_table_coverage(failing_script, ())
    assert exc_fail.value.code is DashWindowsErrorCode.CMAKE_COVERAGE_GAP

    syntax_edge_mod = tmp_path / "SyntaxEdge.cmake"
    syntax_edge_mod.write_text(
        "#[===[.rst:\nMod\n---\n#]===]\n"
        "$ENV{DUMMY_NON_CMD}\n"
        "function()\n"
        "endfunction()\n"
        'set(_quoted_esc "a\\"b#not_comment" # trailing comment\n'
        ")\n"
        "function(uncovered_fn _x)\n"
        '    if("${_x}" STREQUAL "1")\n'
        "        set(_y 1)\n"
        "    endif()\n"
        "endfunction()\n",
        encoding="utf-8",
    )
    parsed = parse_cmake_structural_targets(syntax_edge_mod)
    assert "uncovered_fn" in parsed.functions

    cov_mod = tmp_path / "ModUnderTest.cmake"
    cov_mod.write_text(
        "#[===[.rst:\nMod\n---\n#]===]\n"
        "include_guard(GLOBAL)\n"
        "function(uncovered_fn _x)\n"
        '    if("${_x}" STREQUAL "1")\n'
        "        set(_y 1)\n"
        "    endif()\n"
        "endfunction()\n",
        encoding="utf-8",
    )
    partial_test = tmp_path / "PartialTest.cmake"
    partial_test.write_text(
        f'include("{cov_mod.as_posix()}")\n',
        encoding="utf-8",
    )
    with pytest.raises(DashWindowsError) as exc_gap:
        verify_cmake_table_coverage(partial_test, (cov_mod,))
    assert exc_gap.value.code is DashWindowsErrorCode.CMAKE_COVERAGE_GAP
    assert "uncovered_fn" in str(exc_gap.value)


def test_cli_main_and_module_entrypoint(
    tmp_path: Path,
    monkeypatch: pytest.MonkeyPatch,
    capsys: pytest.CaptureFixture[str],
) -> None:
    """Verify ``main()`` success/failure return codes and ``__main__`` execution.

    Args:
        tmp_path: Pytest temporary directory fixture.
        monkeypatch: Pytest monkeypatch fixture for ``sys.argv``.
        capsys: Pytest stdout/stderr capture fixture.
    """
    assert main(["--repo-root", str(tmp_path)]) == 1
    assert "dash-windows verification failed:" in capsys.readouterr().err

    assert main(["--repo-root", str(REPO_ROOT)]) == 0
    assert "100% CMake table coverage" in capsys.readouterr().out

    script_path = REPO_ROOT / "scripts" / "verify_dash_windows.py"
    monkeypatch.setattr(sys, "argv", [str(script_path), "--repo-root", str(REPO_ROOT)])
    with pytest.raises(SystemExit) as exc_exit:
        runpy.run_path(str(script_path), run_name="__main__")
    assert exc_exit.value.code == 0
