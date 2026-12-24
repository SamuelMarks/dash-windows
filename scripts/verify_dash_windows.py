"""Verification and repository invariant auditor for dash-windows.

Validates zero-patch hygiene, prohibition of CMake ``string(REPLACE)`` /
``file(APPEND)`` source rewriting, Python string replacement, and inline C
polyfills, unpinned ``auto-win-msvc@master`` delegation, standalone Windows
``mkinit`` UCRT linkage isolation, CPack packaging isolation, 100% CMake RST
module/command/parameter documentation coverage, and 100% CMake function, line,
and branch test coverage across ``cmake/DashErrors.cmake`` and
``cmake/GenerateDashTables.cmake``.
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
import tempfile
from collections.abc import Sequence
from dataclasses import dataclass
from enum import Enum
from pathlib import Path


class DashWindowsErrorCode(Enum):
    """Unified error codes covering repository hygiene, CMake doc, and coverage auditing."""

    MISSING_REQUIRED_FILE = "MISSING_REQUIRED_FILE"
    FORBIDDEN_PATCH_FILE = "FORBIDDEN_PATCH_FILE"
    FORBIDDEN_PATCH_COMMAND = "FORBIDDEN_PATCH_COMMAND"
    FORBIDDEN_CMAKE_STRING_FILE_REPLACE = "FORBIDDEN_CMAKE_STRING_FILE_REPLACE"
    FORBIDDEN_PYTHON_STRING_REPLACE = "FORBIDDEN_PYTHON_STRING_REPLACE"
    FORBIDDEN_C_SOURCE_FILE = "FORBIDDEN_C_SOURCE_FILE"
    FORBIDDEN_INLINE_C_POLYFILL = "FORBIDDEN_INLINE_C_POLYFILL"
    PINNED_AUTO_WIN_MSVC = "PINNED_AUTO_WIN_MSVC"
    MISSING_EXCLUDE_FROM_ALL = "MISSING_EXCLUDE_FROM_ALL"
    MISSING_AUTO_WIN_MSVC_DELEGATION = "MISSING_AUTO_WIN_MSVC_DELEGATION"
    WORKFLOW_CMD_ERROR_PROPAGATION = "WORKFLOW_CMD_ERROR_PROPAGATION"
    HOST_BOOTSTRAP_MACRO_LEAK = "HOST_BOOTSTRAP_MACRO_LEAK"
    MISSING_MKINIT_PRERENAME_CLEAN = "MISSING_MKINIT_PRERENAME_CLEAN"
    MISSING_CMAKE_ERROR_ENUM = "MISSING_CMAKE_ERROR_ENUM"
    UNDOCUMENTED_CMAKE_MODULE = "UNDOCUMENTED_CMAKE_MODULE"
    UNDOCUMENTED_CMAKE_FUNCTION = "UNDOCUMENTED_CMAKE_FUNCTION"
    CMAKE_COVERAGE_GAP = "CMAKE_COVERAGE_GAP"


class DashWindowsError(Exception):
    """Typed exception carrying a unified ``DashWindowsErrorCode`` variant."""

    def __init__(self, code: DashWindowsErrorCode, detail: str) -> None:
        """Initialize a typed ``DashWindowsError``.

        Args:
            code: Unified ``DashWindowsErrorCode`` variant classifying the failure.
            detail: Human-readable explanation of the failure.
        """
        super().__init__(f"[{code.value}] {detail}")
        self.code: DashWindowsErrorCode = code
        self.detail: str = detail


ALLOWED_C_FILES: frozenset[str] = frozenset({
    "tests/dash_test_harness.h",
    "tests/dash_test_main.c",
})

IGNORED_TOP_DIRS: frozenset[str] = frozenset({
    ".git",
    ".mypy_cache",
    ".pytest_cache",
    ".ruff_cache",
    "__pycache__",
    "_CPack_Packages",
    "auto-win-msvc",
    "dash",
})

CMAKE_STRING_FILE_REPLACE_RE: re.Pattern[str] = re.compile(
    r"(?i)(string\s*\(\s*(?:REGEX|REPLACE|CONFIGURE)|file\s*\(\s*(?:WRITE|APPEND|READ))"
)

PYTHON_STRING_REPLACE_RE: re.Pattern[str] = re.compile(r"(?:\.[r]eplace\s*\(|\bre\.[s]ubn?\s*\()")

CMAKE_RST_HEADER_RE: re.Pattern[str] = re.compile(r"#\[=+\[\.rst:")

INLINE_C_POLYFILL_RE: re.Pattern[str] = re.compile(
    r"(#pragma\s+warning\s*\(\s*disable|_DASH_WINE_FORKSHELL_BRIDGE|"
    r"_dash_wine_subshell_save|RtlCloneUserProcess|/wd\d{4}\b)"
)


@dataclass(frozen=True)
class CMakeStructuralTargets:
    """Expected executable commands, functions, and branches parsed from a CMake module.

    Attributes:
        functions: Lowercase names of ``function(...)`` definitions in the file.
        statement_lines: 1-based line numbers of all executable CMake command calls.
        branch_lines: 1-based line numbers of all ``if(...)`` and ``elseif(...)`` commands.
    """

    functions: frozenset[str]
    statement_lines: frozenset[int]
    branch_lines: frozenset[int]


@dataclass(frozen=True)
class AuditReport:
    """Immutable summary of a completed dash-windows repository audit.

    Attributes:
        repo_root: Canonical path to the audited dash-windows repository.
        checked_files: Total number of repository files scanned.
        documented_cmake_functions: Total number of verified CMake functions.
    """

    repo_root: Path
    checked_files: int
    documented_cmake_functions: int


def iter_repo_files(repo_root: Path) -> list[Path]:
    """Collect tracked-candidate files in ``repo_root`` excluding build/cache trees.

    Args:
        repo_root: Root directory of the dash-windows repository.

    Returns:
        Sorted list of relative file paths inside ``repo_root``.
    """
    collected: list[Path] = []
    for entry in sorted(repo_root.rglob("*")):
        if not entry.is_file():
            continue
        rel = entry.relative_to(repo_root)
        top = rel.parts[0]
        if top in IGNORED_TOP_DIRS or top.startswith("build") or top.startswith("_dash_"):
            continue
        if "__pycache__" in rel.parts or entry.name.startswith(".coverage"):
            continue
        collected.append(rel)
    return collected


def verify_cmake_function_docs(module_path: Path, content: str) -> int:
    """Verify 100% ``.. command::`` and parameter documentation in a CMake file.

    Args:
        module_path: Path to the CMake file being audited.
        content: Full UTF-8 text of ``module_path``.

    Returns:
        Number of documented CMake ``function(...)`` definitions in ``module_path``.

    Raises:
        DashWindowsError: If any CMake function or formal parameter lacks RST docs.
    """
    func_defs = re.findall(
        r"^function\(\s*([A-Za-z0-9_]+)(?:\s+([A-Za-z0-9_\s]+))?\)",
        content,
        flags=re.MULTILINE,
    )
    for func_name, raw_params in func_defs:
        doc_match = re.search(
            rf"\.\.\s+command::\s+{re.escape(func_name)}\b(.*?)(?=\n\.\.\s+command::|#\]===)",
            content,
            flags=re.DOTALL,
        )
        if doc_match is None:
            raise DashWindowsError(
                DashWindowsErrorCode.UNDOCUMENTED_CMAKE_FUNCTION,
                f"Undocumented CMake function '{func_name}' in {module_path.name}",
            )
        doc_block = doc_match.group(1)
        params = [tok for tok in raw_params.split() if tok]
        for param in params:
            if f"``{param}``" not in doc_block:
                raise DashWindowsError(
                    DashWindowsErrorCode.UNDOCUMENTED_CMAKE_FUNCTION,
                    f"Undocumented parameter '{param}' on CMake function '{func_name}'",
                )
    return len(func_defs)


def verify_hygiene_and_c_policy(repo_root: Path, rel_files: Sequence[Path]) -> int:
    """Verify zero-patch rules, zero string/file replace, C policy, and CMake docs.

    Args:
        repo_root: Root directory of the dash-windows repository.
        rel_files: Relative repository file paths returned by ``iter_repo_files``.

    Returns:
        Total number of verified documented CMake functions across all CMake files.

    Raises:
        DashWindowsError: If any hygiene, C policy, or CMake documentation check fails.
    """
    patch_cmd_re = re.compile(r"\b(git\s+apply|PATCH_COMMAND)\b")
    exempt_patch_pygrep = {
        ".pre-commit-config.yaml",
        "scripts/verify_dash_windows.py",
        "scripts/test_verify_dash_windows.py",
    }
    documented_fn_total = 0

    for rel in rel_files:
        posix_rel = rel.as_posix()
        suffix_lower = rel.suffix.lower()
        if suffix_lower in {".patch", ".diff"}:
            raise DashWindowsError(
                DashWindowsErrorCode.FORBIDDEN_PATCH_FILE,
                f"Prohibited patch/diff file present: {posix_rel}",
            )
        if suffix_lower in {".c", ".h"} and posix_rel not in ALLOWED_C_FILES:
            raise DashWindowsError(
                DashWindowsErrorCode.FORBIDDEN_C_SOURCE_FILE,
                f"Unauthorized C source/header file in dash-windows: {posix_rel}",
            )
        full_path = repo_root / rel
        text = full_path.read_text(encoding="utf-8", errors="replace")
        if posix_rel not in exempt_patch_pygrep and patch_cmd_re.search(text) is not None:
            raise DashWindowsError(
                DashWindowsErrorCode.FORBIDDEN_PATCH_COMMAND,
                f"Prohibited git apply or PATCH_COMMAND found in {posix_rel}",
            )
        is_cmake_file = rel.name == "CMakeLists.txt" or suffix_lower == ".cmake"
        if is_cmake_file:
            if CMAKE_RST_HEADER_RE.search(text) is None:
                raise DashWindowsError(
                    DashWindowsErrorCode.UNDOCUMENTED_CMAKE_MODULE,
                    f"Missing #[===[.rst: module documentation header in {posix_rel}",
                )
            if CMAKE_STRING_FILE_REPLACE_RE.search(text) is not None:
                raise DashWindowsError(
                    DashWindowsErrorCode.FORBIDDEN_CMAKE_STRING_FILE_REPLACE,
                    f"Prohibited CMake string/file replace command in {posix_rel}",
                )
            if INLINE_C_POLYFILL_RE.search(text) is not None:
                raise DashWindowsError(
                    DashWindowsErrorCode.FORBIDDEN_INLINE_C_POLYFILL,
                    f"Prohibited inline C polyfill or warning suppression in {posix_rel}",
                )
            documented_fn_total += verify_cmake_function_docs(full_path, text)
        if suffix_lower == ".py" and PYTHON_STRING_REPLACE_RE.search(text) is not None:
            raise DashWindowsError(
                DashWindowsErrorCode.FORBIDDEN_PYTHON_STRING_REPLACE,
                f"Prohibited Python string replace / re.sub call in {posix_rel}",
            )
    return documented_fn_total


def verify_cmakelists(cmake_path: Path) -> None:
    """Verify top-level ``CMakeLists.txt`` unpinning, CPack isolation, and delegation.

    Args:
        cmake_path: Path to ``CMakeLists.txt``.

    Raises:
        DashWindowsError: If ``CMakeLists.txt`` is missing or violates an invariant.
    """
    if not cmake_path.is_file():
        raise DashWindowsError(
            DashWindowsErrorCode.MISSING_REQUIRED_FILE,
            f"Missing CMakeLists.txt at {cmake_path}",
        )
    content = cmake_path.read_text(encoding="utf-8")
    if re.search(r'AUTO_WIN_MSVC[A-Z_]*\s+"[0-9a-f]{40}"', content) is not None:
        raise DashWindowsError(
            DashWindowsErrorCode.PINNED_AUTO_WIN_MSVC,
            "CMakeLists.txt pins auto-win-msvc to a commit SHA instead of master",
        )
    if 'set(AUTO_WIN_MSVC_GIT_TAG "master")' not in content:
        raise DashWindowsError(
            DashWindowsErrorCode.PINNED_AUTO_WIN_MSVC,
            'CMakeLists.txt must define set(AUTO_WIN_MSVC_GIT_TAG "master")',
        )
    awm_decl = re.search(
        r"FetchContent_Declare\(\s*auto_win_msvc\b(.*?)\)",
        content,
        flags=re.DOTALL,
    )
    if awm_decl is None or "EXCLUDE_FROM_ALL" not in awm_decl.group(1):
        raise DashWindowsError(
            DashWindowsErrorCode.MISSING_EXCLUDE_FROM_ALL,
            "FetchContent_Declare(auto_win_msvc ...) must specify EXCLUDE_FROM_ALL",
        )
    required_delegation_markers = (
        "auto_win_msvc_transform_sources(",
        "/FIauto-win-msvc-configure.h",
        "-fi=auto-win-msvc-configure.h",
        "-include auto-win-msvc-configure.h",
        "target_link_libraries(dash PRIVATE auto-win-msvc)",
    )
    for marker in required_delegation_markers:
        if marker not in content:
            raise DashWindowsError(
                DashWindowsErrorCode.MISSING_AUTO_WIN_MSVC_DELEGATION,
                f"CMakeLists.txt missing auto-win-msvc delegation marker: {marker}",
            )


def verify_workflow(workflow_path: Path) -> None:
    """Verify ``.github/workflows/release.yml`` unpins ``auto-win-msvc`` and propagates errors.

    Args:
        workflow_path: Path to ``.github/workflows/release.yml``.

    Raises:
        DashWindowsError: If the workflow is missing, pinned, or drops ``cmd.exe`` exit codes.
    """
    if not workflow_path.is_file():
        raise DashWindowsError(
            DashWindowsErrorCode.MISSING_REQUIRED_FILE,
            f"Missing release workflow at {workflow_path}",
        )
    content = workflow_path.read_text(encoding="utf-8")
    checkout_match = re.search(
        r"repository:\s*SamuelMarks/auto-win-msvc\s+ref:\s*([^\s]+)",
        content,
    )
    if checkout_match is None or checkout_match.group(1) != "master":
        raise DashWindowsError(
            DashWindowsErrorCode.PINNED_AUTO_WIN_MSVC,
            "release.yml must checkout SamuelMarks/auto-win-msvc with ref: master",
        )
    required_cmd_guards = (
        "ctest --test-dir build -C Release --output-on-failure || exit /b 1",
        "cpack -C Release -G ZIP || exit /b 1",
        "cpack -C Release -G NSIS || exit /b 1",
    )
    for expected_line in required_cmd_guards:
        if expected_line not in content:
            raise DashWindowsError(
                DashWindowsErrorCode.WORKFLOW_CMD_ERROR_PROPAGATION,
                f"release.yml missing cmd.exe failure guard: {expected_line}",
            )


def verify_cmake_errors_and_tables(errors_path: Path, tables_path: Path) -> None:
    """Verify ``cmake/DashErrors.cmake`` and ``cmake/GenerateDashTables.cmake`` invariants.

    Args:
        errors_path: Path to ``cmake/DashErrors.cmake``.
        tables_path: Path to ``cmake/GenerateDashTables.cmake``.

    Raises:
        DashWindowsError: If either module is missing, lacks the unified error enum,
            embeds inline C shims, or leaks runtime macros into host bootstrap tools.
    """
    if not errors_path.is_file():
        raise DashWindowsError(
            DashWindowsErrorCode.MISSING_REQUIRED_FILE,
            f"Missing DashErrors.cmake at {errors_path}",
        )
    errors_content = errors_path.read_text(encoding="utf-8")
    if "set(DASH_WINDOWS_ERROR_CODES" not in errors_content:
        raise DashWindowsError(
            DashWindowsErrorCode.MISSING_CMAKE_ERROR_ENUM,
            "DashErrors.cmake must define unified set(DASH_WINDOWS_ERROR_CODES ...)",
        )

    if not tables_path.is_file():
        raise DashWindowsError(
            DashWindowsErrorCode.MISSING_REQUIRED_FILE,
            f"Missing GenerateDashTables.cmake at {tables_path}",
        )
    content = tables_path.read_text(encoding="utf-8")
    if INLINE_C_POLYFILL_RE.search(content) is not None:
        raise DashWindowsError(
            DashWindowsErrorCode.FORBIDDEN_INLINE_C_POLYFILL,
            "GenerateDashTables.cmake must not emit inline C polyfills or #pragma warning",
        )
    for host_tool in ("mknodes", "mksyntax", "mksignames", "mkinit"):
        pattern = (
            r'target_compile_definitions\(["\s]*'
            rf"{host_tool}\s+PRIVATE\s+"
            r"[^\n]*AUTO_WIN_MSVC_NO_FUNCTION_MACROS=1"
        )
        if re.search(pattern, content) is None:
            raise DashWindowsError(
                DashWindowsErrorCode.HOST_BOOTSTRAP_MACRO_LEAK,
                f"Host bootstrap tool '{host_tool}' must define AUTO_WIN_MSVC_NO_FUNCTION_MACROS=1",
            )
    if "AUTO_WIN_MSVC_TARGET_CONSTANTS_ONLY=1" not in content:
        raise DashWindowsError(
            DashWindowsErrorCode.HOST_BOOTSTRAP_MACRO_LEAK,
            "mksignames must define AUTO_WIN_MSVC_TARGET_CONSTANTS_ONLY=1 for Windows/DOS targets",
        )


def verify_generate_dash_headers(module_path: Path) -> None:
    """Verify ``cmake/GenerateDashHeaders.cmake`` bootstrap pre-rename cleanup invariants.

    Args:
        module_path: Path to ``cmake/GenerateDashHeaders.cmake``.

    Raises:
        DashWindowsError: If ``GenerateDashHeaders.cmake`` is missing or omits cleanup.
    """
    if not module_path.is_file():
        raise DashWindowsError(
            DashWindowsErrorCode.MISSING_REQUIRED_FILE,
            f"Missing GenerateDashHeaders.cmake at {module_path}",
        )
    content = module_path.read_text(encoding="utf-8")
    if (
        '"${DASH_GEN_GENERATED_DIR}/init.c"' not in content
        or '"${DASH_GEN_GENERATED_DIR}/init.c.new"' not in content
        or "file(REMOVE" not in content
    ):
        raise DashWindowsError(
            DashWindowsErrorCode.MISSING_MKINIT_PRERENAME_CLEAN,
            "GenerateDashHeaders.cmake must remove stale init.c and init.c.new before mkinit",
        )


def parse_cmake_structural_targets(module_path: Path) -> CMakeStructuralTargets:
    """Extract all function names, statement lines, and branch lines from a CMake module.

    Args:
        module_path: Path to the CMake module to parse.

    Returns:
        ``CMakeStructuralTargets`` containing expected functions, lines, and branches.
    """
    in_rst = False
    paren_depth = 0
    functions: set[str] = set()
    statement_lines: set[int] = set()
    branch_lines: set[int] = set()

    for lineno, raw_line in enumerate(
        module_path.read_text(encoding="utf-8").splitlines(),
        start=1,
    ):
        stripped = raw_line.strip()
        if not in_rst and stripped.startswith("#[") and "[.rst:" in stripped:
            in_rst = True
            continue
        if in_rst:
            in_rst = not stripped.endswith("]")
            continue
        if not stripped or stripped.startswith("#"):
            continue
        if paren_depth == 0:
            cmd_match = re.match(r"^([A-Za-z_][A-Za-z0-9_]*)\s*\(", stripped)
            if cmd_match is not None:
                cname = cmd_match.group(1).lower()
                statement_lines.add(lineno)
                if cname in {"if", "elseif"}:
                    branch_lines.add(lineno)
                elif cname == "function":
                    fn_match = re.match(
                        r"^function\(\s*([A-Za-z0-9_]+)",
                        stripped,
                        flags=re.IGNORECASE,
                    )
                    if fn_match is not None:
                        functions.add(fn_match.group(1).lower())
        in_quotes = False
        escaped = False
        for ch in raw_line:
            if escaped:
                escaped = False
                continue
            if ch == "\\":
                escaped = True
                continue
            if ch == '"':
                in_quotes = not in_quotes
            elif not in_quotes:
                if ch == "#":
                    break
                if ch == "(":
                    paren_depth += 1
                elif ch == ")":
                    paren_depth -= 1

    return CMakeStructuralTargets(
        functions=frozenset(functions),
        statement_lines=frozenset(statement_lines),
        branch_lines=frozenset(branch_lines),
    )


def verify_cmake_table_coverage(test_script: Path, covered_modules: Sequence[Path]) -> None:
    """Execute ``test_script`` under ``--trace-format=json-v1`` and require 100% coverage.

    Verifies 100% function coverage, 100% statement/line coverage, and 100%
    ``TRUE`` + ``FALSE`` branch coverage across all ``covered_modules``.

    Args:
        test_script: Path to ``cmake/TestDashTables.cmake``.
        covered_modules: Sequence of CMake modules that must achieve 100% coverage.

    Raises:
        DashWindowsError: If ``test_script`` is missing, fails, or leaves any
            function, line, or branch uncovered.
    """
    if not test_script.is_file():
        raise DashWindowsError(
            DashWindowsErrorCode.MISSING_REQUIRED_FILE,
            f"Missing CMake unit test suite at {test_script}",
        )

    resolved_targets = [mod.resolve() for mod in covered_modules]
    exec_lines: dict[Path, set[int]] = {mod: set() for mod in resolved_targets}
    branch_true: dict[Path, set[int]] = {mod: set() for mod in resolved_targets}
    branch_false: dict[Path, set[int]] = {mod: set() for mod in resolved_targets}
    called_cmds: set[str] = set()

    with tempfile.TemporaryDirectory() as tmp_dir_str:
        tmp_dir = Path(tmp_dir_str)
        main_trace = tmp_dir / "main_trace.jsonl"
        sub_trace = tmp_dir / "sub_trace.jsonl"
        proc = subprocess.run(
            [
                "cmake",
                f"-DDASH_TRACE_SUBPROC_FILE={sub_trace}",
                "--trace-expand",
                "--trace-format=json-v1",
                f"--trace-redirect={main_trace}",
                "-P",
                str(test_script),
            ],
            cwd=str(tmp_dir),
            capture_output=True,
            text=True,
            check=False,
        )
        if proc.returncode != 0:
            raise DashWindowsError(
                DashWindowsErrorCode.CMAKE_COVERAGE_GAP,
                f"CMake unit test suite failed (rc={proc.returncode}): {proc.stderr}",
            )

        trace_files = [tp for tp in (main_trace, sub_trace) if tp.is_file()]
        for trace_path in trace_files:
            events: list[dict[str, object]] = []
            for raw_json in trace_path.read_text(encoding="utf-8").splitlines():
                parsed: dict[str, object] = json.loads(raw_json)
                if "cmd" in parsed:
                    events.append(parsed)

            for idx, ev in enumerate(events):
                cmd_str = str(ev["cmd"]).lower()
                called_cmds.add(cmd_str)
                ev_file = Path(str(ev["file"])).resolve()
                if ev_file not in exec_lines:
                    continue
                ev_line = int(str(ev["line"]))
                exec_lines[ev_file].add(ev_line)
                if cmd_str in {"if", "elseif"}:
                    nxt_cmd = str(events[idx + 1]["cmd"]).lower()
                    if nxt_cmd in {"elseif", "else", "endif"}:
                        branch_false[ev_file].add(ev_line)
                    else:
                        branch_true[ev_file].add(ev_line)

    for target in resolved_targets:
        structural = parse_cmake_structural_targets(target)
        miss_fns = sorted(structural.functions - called_cmds)
        miss_lines = sorted(structural.statement_lines - exec_lines[target])
        miss_true = sorted(structural.branch_lines - branch_true[target])
        miss_false = sorted(structural.branch_lines - branch_false[target])
        if miss_fns or miss_lines or miss_true or miss_false:
            raise DashWindowsError(
                DashWindowsErrorCode.CMAKE_COVERAGE_GAP,
                f"{target.name} <100% coverage: fns={miss_fns}, "
                f"lines={miss_lines}, true_br={miss_true}, false_br={miss_false}",
            )


def audit_repository(repo_root: Path, *, check_cmake_coverage: bool = True) -> AuditReport:
    """Run all dash-windows repository hygiene, delegation, CI, doc, and coverage checks.

    Args:
        repo_root: Root directory of the dash-windows repository to audit.
        check_cmake_coverage: Execute CMake ``json-v1`` trace coverage verification.

    Returns:
        Completed ``AuditReport`` describing the verified repository state.
    """
    resolved_root = repo_root.resolve()
    rel_files = iter_repo_files(resolved_root)
    doc_fn_count = verify_hygiene_and_c_policy(resolved_root, rel_files)
    verify_cmakelists(resolved_root / "CMakeLists.txt")
    verify_workflow(resolved_root / ".github" / "workflows" / "release.yml")
    errors_cmake = resolved_root / "cmake" / "DashErrors.cmake"
    tables_cmake = resolved_root / "cmake" / "GenerateDashTables.cmake"
    verify_cmake_errors_and_tables(errors_cmake, tables_cmake)
    verify_generate_dash_headers(resolved_root / "cmake" / "GenerateDashHeaders.cmake")
    if check_cmake_coverage:
        verify_cmake_table_coverage(
            resolved_root / "cmake" / "TestDashTables.cmake",
            (errors_cmake, tables_cmake),
        )
    return AuditReport(
        repo_root=resolved_root,
        checked_files=len(rel_files),
        documented_cmake_functions=doc_fn_count,
    )


def build_arg_parser() -> argparse.ArgumentParser:
    """Construct the CLI argument parser for ``verify_dash_windows``.

    Returns:
        Configured ``argparse.ArgumentParser`` instance.
    """
    default_root = Path(__file__).resolve().parent.parent
    parser = argparse.ArgumentParser(
        prog="verify_dash_windows",
        description="Verify dash-windows zero-patch, delegation, CI, doc, and CMake coverage.",
    )
    parser.add_argument(
        "--repo-root",
        type=Path,
        default=default_root,
        help="Path to the dash-windows repository root.",
    )
    return parser


def main(argv: Sequence[str] | None = None) -> int:
    """CLI entry point auditing a ``dash-windows`` checkout.

    Args:
        argv: Optional CLI argument vector (defaults to ``sys.argv[1:]`` when ``None``).

    Returns:
        Exit code ``0`` when all invariants pass, or ``1`` on verification failure.
    """
    parser = build_arg_parser()
    args = parser.parse_args(list(argv) if argv is not None else None)
    repo_root: Path = args.repo_root
    try:
        report = audit_repository(repo_root)
    except DashWindowsError as exc:
        sys.stderr.write(f"dash-windows verification failed: {exc}\n")
        return 1
    sys.stdout.write(
        f"dash-windows verified ({report.checked_files} files, "
        f"{report.documented_cmake_functions} documented CMake functions, "
        "100% CMake table coverage).\n"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
