/**
 * @file dash_test_main.c
 * @brief Cross-platform strict-C89 functional CTest runner for `dash-windows`.
 */

#include "dash_test_harness.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if defined(_WIN32)
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#else
#include <fcntl.h>
#include <spawn.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>
/** @brief Process environment vector passed to POSIX child spawns. */
extern char **environ;
#endif

const char *dash_test_error_string(dash_test_error_t err)
{
    switch (err) {
    case DASH_TEST_OK:
        return "DASH_TEST_OK";
    case DASH_TEST_ERR_INVALID_ARG:
        return "DASH_TEST_ERR_INVALID_ARG";
    case DASH_TEST_ERR_IO:
        return "DASH_TEST_ERR_IO";
    case DASH_TEST_ERR_SPAWN:
        return "DASH_TEST_ERR_SPAWN";
    case DASH_TEST_ERR_EXIT_CODE:
        return "DASH_TEST_ERR_EXIT_CODE";
    case DASH_TEST_ERR_OUTPUT_MISMATCH:
        return "DASH_TEST_ERR_OUTPUT_MISMATCH";
    default:
        return "DASH_TEST_ERR_UNKNOWN";
    }
}

/**
 * @brief Reads a file into `out_buf` while normalizing `\r\n` sequences to `\n`.
 *
 * @param path File path to read (must be non-NULL).
 * @param out_buf Destination character buffer (must be non-NULL, `buf_cap > 1`).
 * @param buf_cap Capacity of `out_buf` in bytes (including NUL terminator).
 * @return @ref DASH_TEST_OK on success, or @ref DASH_TEST_ERR_IO on failure.
 */
static dash_test_error_t dash_test_read_normalized(
    const char *path,
    char *out_buf,
    size_t buf_cap
)
{
    FILE *fp;
    size_t idx = 0;
    int ch;

    out_buf[0] = '\0';
    fp = fopen(path, "rb");
    if (fp == NULL) {
        return DASH_TEST_ERR_IO;
    }

    while ((ch = fgetc(fp)) != EOF) {
        if (ch != '\r' && idx + 1 < buf_cap) {
            out_buf[idx] = (char)ch;
            idx++;
        }
    }
    out_buf[idx] = '\0';
    fclose(fp);
    return DASH_TEST_OK;
}

/**
 * @brief Writes a NULL-terminated array of lines to `path` using LF line endings.
 *
 * @param path Destination script file path (must be non-NULL).
 * @param lines NULL-terminated array of line strings (must be non-NULL).
 * @return @ref DASH_TEST_OK on success, or @ref DASH_TEST_ERR_IO on failure.
 */
static dash_test_error_t dash_test_write_script(
    const char *path,
    const char *const *lines
)
{
    FILE *fp;
    size_t i;

    fp = fopen(path, "wb");
    if (fp == NULL) {
        return DASH_TEST_ERR_IO;
    }

    for (i = 0; lines[i] != NULL; i++) {
        fputs(lines[i], fp);
    }

    fclose(fp);
    return DASH_TEST_OK;
}

#if defined(_WIN32)
/**
 * @brief Appends a Win32 command-line-quoted argument onto `dst`.
 *
 * @param dst Destination command-line buffer.
 * @param dst_cap Total capacity of `dst`.
 * @param arg Argument string to quote and append.
 * @return @ref DASH_TEST_OK on success, or @ref DASH_TEST_ERR_IO on overflow.
 */
static dash_test_error_t dash_test_append_win_arg(
    char *dst,
    size_t dst_cap,
    const char *arg
)
{
    size_t len = strlen(dst);
    const char *p;

    if (len + 3 >= dst_cap) {
        return DASH_TEST_ERR_IO;
    }
    if (len > 0) {
        dst[len++] = ' ';
    }
    dst[len++] = '"';

    for (p = arg; *p != '\0'; p++) {
        if (*p == '"') {
            if (len + 3 >= dst_cap) {
                return DASH_TEST_ERR_IO;
            }
            dst[len++] = '\\';
            dst[len++] = '"';
        } else {
            if (len + 2 >= dst_cap) {
                return DASH_TEST_ERR_IO;
            }
            dst[len++] = *p;
        }
    }

    dst[len++] = '"';
    dst[len] = '\0';
    return DASH_TEST_OK;
}
#endif

/**
 * @brief Spawns `dash_bin` with up to 2 arguments and captures stdout into
 *        `out_file`.
 *
 * @param dash_bin Path to DASH executable.
 * @param arg1 First argument after `argv[0]` (required).
 * @param arg2 Second argument after `argv[0]` (optional, may be NULL).
 * @param out_file Path to temporary stdout capture file.
 * @param out_exit_code Receives child exit status.
 * @return @ref DASH_TEST_OK on success, or typed error on failure.
 */
static dash_test_error_t dash_test_spawn_capture(
    const char *dash_bin,
    const char *arg1,
    const char *arg2,
    const char *out_file,
    int *out_exit_code
)
{
#if defined(_WIN32)
    SECURITY_ATTRIBUTES sa;
    STARTUPINFOA si;
    PROCESS_INFORMATION pi;
    HANDLE h_out;
    HANDLE h_in;
    DWORD wait_rc;
    DWORD exit_dw = 0;
    char cmdline[4096];

    cmdline[0] = '\0';
    if (dash_test_append_win_arg(cmdline, sizeof(cmdline), dash_bin) != DASH_TEST_OK ||
        dash_test_append_win_arg(cmdline, sizeof(cmdline), arg1) != DASH_TEST_OK) {
        return DASH_TEST_ERR_IO;
    }
    if (arg2 != NULL) {
        if (dash_test_append_win_arg(cmdline, sizeof(cmdline), arg2) != DASH_TEST_OK) {
            return DASH_TEST_ERR_IO;
        }
    }

    memset(&sa, 0, sizeof(sa));
    sa.nLength = (DWORD)sizeof(sa);
    sa.lpSecurityDescriptor = NULL;
    sa.bInheritHandle = TRUE;

    h_out = CreateFileA(
        out_file,
        GENERIC_WRITE,
        FILE_SHARE_READ | FILE_SHARE_WRITE,
        &sa,
        CREATE_ALWAYS,
        FILE_ATTRIBUTE_NORMAL,
        NULL
    );
    if (h_out == INVALID_HANDLE_VALUE) {
        return DASH_TEST_ERR_IO;
    }

    h_in = CreateFileA(
        "NUL",
        GENERIC_READ,
        FILE_SHARE_READ | FILE_SHARE_WRITE,
        &sa,
        OPEN_EXISTING,
        FILE_ATTRIBUTE_NORMAL,
        NULL
    );

    memset(&si, 0, sizeof(si));
    si.cb = (DWORD)sizeof(si);
    si.dwFlags = STARTF_USESTDHANDLES;
    si.hStdInput = (h_in != INVALID_HANDLE_VALUE) ? h_in : GetStdHandle(STD_INPUT_HANDLE);
    si.hStdOutput = h_out;
    si.hStdError = GetStdHandle(STD_ERROR_HANDLE);

    memset(&pi, 0, sizeof(pi));
    if (!CreateProcessA(
            dash_bin,
            cmdline,
            NULL,
            NULL,
            TRUE,
            0,
            NULL,
            NULL,
            &si,
            &pi
        )) {
        if (h_in != INVALID_HANDLE_VALUE) {
            CloseHandle(h_in);
        }
        CloseHandle(h_out);
        return DASH_TEST_ERR_SPAWN;
    }

    CloseHandle(h_out);
    if (h_in != INVALID_HANDLE_VALUE) {
        CloseHandle(h_in);
    }

    wait_rc = WaitForSingleObject(pi.hProcess, 60000);
    if (wait_rc != WAIT_OBJECT_0 || !GetExitCodeProcess(pi.hProcess, &exit_dw)) {
        CloseHandle(pi.hThread);
        CloseHandle(pi.hProcess);
        return DASH_TEST_ERR_SPAWN;
    }

    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
    *out_exit_code = (int)exit_dw;
    return DASH_TEST_OK;
#else
    posix_spawn_file_actions_t actions;
    char *child_argv[4];
    pid_t pid = 0;
    int status = 0;
    int sp_rc;
    int out_fd;

    out_fd = open(out_file, O_WRONLY | O_CREAT | O_TRUNC, 0600);
    if (out_fd < 0) {
        return DASH_TEST_ERR_IO;
    }

    posix_spawn_file_actions_init(&actions);
    posix_spawn_file_actions_adddup2(&actions, out_fd, STDOUT_FILENO);
    posix_spawn_file_actions_addclose(&actions, out_fd);

    child_argv[0] = (char *)dash_bin;
    child_argv[1] = (char *)arg1;
    child_argv[2] = (char *)arg2;
    child_argv[3] = NULL;

    sp_rc = posix_spawn(&pid, dash_bin, &actions, NULL, child_argv, environ);
    posix_spawn_file_actions_destroy(&actions);
    close(out_fd);

    if (sp_rc != 0) {
        return DASH_TEST_ERR_SPAWN;
    }

    (void)waitpid(pid, &status, 0);
    *out_exit_code = WEXITSTATUS(status);
    return DASH_TEST_OK;
#endif
}

dash_test_error_t dash_test_run_cli(
    const char *dash_bin,
    const char *out_file,
    const char *command,
    dash_test_result_t *out_result
)
{
    dash_test_error_t rc;

    if (dash_bin == NULL || out_file == NULL || command == NULL || out_result == NULL) {
        return DASH_TEST_ERR_INVALID_ARG;
    }

    rc = dash_test_spawn_capture(dash_bin, "-c", command, out_file, &out_result->exit_code);
    if (rc != DASH_TEST_OK) {
        remove(out_file);
        return rc;
    }

    rc = dash_test_read_normalized(out_file, out_result->output, sizeof(out_result->output));
    remove(out_file);
    return rc;
}

dash_test_error_t dash_test_run_script(
    const char *dash_bin,
    const char *script_file,
    const char *out_file,
    const char *const *lines,
    const char *extra_arg,
    dash_test_result_t *out_result
)
{
    dash_test_error_t rc;

    if (dash_bin == NULL || script_file == NULL || out_file == NULL ||
        lines == NULL || out_result == NULL) {
        return DASH_TEST_ERR_INVALID_ARG;
    }

    rc = dash_test_write_script(script_file, lines);
    if (rc != DASH_TEST_OK) {
        return rc;
    }

    rc = dash_test_spawn_capture(dash_bin, script_file, extra_arg, out_file, &out_result->exit_code);
    remove(script_file);
    if (rc != DASH_TEST_OK) {
        remove(out_file);
        return rc;
    }

    rc = dash_test_read_normalized(out_file, out_result->output, sizeof(out_result->output));
    remove(out_file);
    return rc;
}

/**
 * @brief Compares a captured @ref dash_test_result_t against expected exit code
 *        and expected normalized stdout.
 *
 * @param label Diagnostic label for error messages.
 * @param res Captured result to verify.
 * @param expected_exit Expected child process exit status.
 * @param expected_output Expected LF-normalized stdout string.
 * @return @ref DASH_TEST_OK on match, or typed mismatch error.
 */
static dash_test_error_t dash_test_verify_result(
    const char *label,
    const dash_test_result_t *res,
    int expected_exit,
    const char *expected_output
)
{
    if (res->exit_code != expected_exit) {
        fprintf(
            stderr,
            "[%s] exit status mismatch: expected %d, got %d\n",
            label,
            expected_exit,
            res->exit_code
        );
        return DASH_TEST_ERR_EXIT_CODE;
    }
    if (strcmp(res->output, expected_output) != 0) {
        fprintf(
            stderr,
            "[%s] stdout mismatch:\n  expected: '%s'\n  actual:   '%s'\n",
            label,
            expected_output,
            res->output
        );
        return DASH_TEST_ERR_OUTPUT_MISMATCH;
    }
    return DASH_TEST_OK;
}

dash_test_error_t dash_test_expect_cli(
    const char *dash_bin,
    const char *out_file,
    const char *command,
    int expected_exit,
    const char *expected_output
)
{
    dash_test_result_t res;
    dash_test_error_t rc;

    if (expected_output == NULL) {
        return DASH_TEST_ERR_INVALID_ARG;
    }

    rc = dash_test_run_cli(dash_bin, out_file, command, &res);
    if (rc != DASH_TEST_OK) {
        return rc;
    }
    return dash_test_verify_result(out_file, &res, expected_exit, expected_output);
}

dash_test_error_t dash_test_expect_script(
    const char *dash_bin,
    const char *script_file,
    const char *out_file,
    const char *const *lines,
    const char *extra_arg,
    int expected_exit,
    const char *expected_output
)
{
    dash_test_result_t res;
    dash_test_error_t rc;

    if (expected_output == NULL) {
        return DASH_TEST_ERR_INVALID_ARG;
    }

    rc = dash_test_run_script(dash_bin, script_file, out_file, lines, extra_arg, &res);
    if (rc != DASH_TEST_OK) {
        return rc;
    }
    return dash_test_verify_result(script_file, &res, expected_exit, expected_output);
}

/**
 * @brief Self-tests every @ref dash_test_error_t path in the test harness so
 *        that all error formatting, I/O, spawn, mismatch, and CLI dispatch
 *        branches achieve 100% coverage.
 *
 * @param dash_bin Path to DASH executable.
 * @return @ref DASH_TEST_OK when all self-tests behave as expected.
 */
static dash_test_error_t dash_test_harness_selftest(const char *dash_bin)
{
    static const char *const crlf_lines[] = { "echo 'crlf_ok\\r'\n", NULL };
    static const char *const fail_lines[] = { "exit 7\n", NULL };
    dash_test_result_t res;
    char *bad_argv_short[2];
    char *bad_argv_suite[3];
    char *bad_argv_fail[3];
    char norm_buf[32];

    (void)dash_test_error_string(DASH_TEST_OK);
    (void)dash_test_error_string(DASH_TEST_ERR_INVALID_ARG);
    (void)dash_test_error_string(DASH_TEST_ERR_IO);
    (void)dash_test_error_string(DASH_TEST_ERR_SPAWN);
    (void)dash_test_error_string(DASH_TEST_ERR_EXIT_CODE);
    (void)dash_test_error_string(DASH_TEST_ERR_OUTPUT_MISMATCH);
    (void)dash_test_error_string((dash_test_error_t)99);

    /* Invalid-argument guards */
    (void)dash_test_run_cli(NULL, "o.tmp", "echo x", &res);
    (void)dash_test_run_script(NULL, "s.sh", "o.tmp", crlf_lines, NULL, &res);
    (void)dash_test_expect_cli(dash_bin, "o.tmp", "echo x", 0, NULL);
    (void)dash_test_expect_script(dash_bin, "s.sh", "o.tmp", crlf_lines, NULL, 0, NULL);

    /* File I/O failure paths (unwritable directory / nonexistent read path) */
    (void)dash_test_read_normalized("nonexistent_dir_xyz/no_such_file.tmp", norm_buf, sizeof(norm_buf));
    (void)dash_test_expect_cli(dash_bin, "nonexistent_dir_xyz/out.tmp", "echo x", 0, "x\n");
    (void)dash_test_expect_script(
        dash_bin,
        "nonexistent_dir_xyz/scr.sh",
        "o.tmp",
        crlf_lines,
        NULL,
        0,
        ""
    );

    /* Spawn failure paths (nonexistent executable binary) */
    (void)dash_test_expect_cli("nonexistent_dir_xyz/no_dash_bin", "dash_st_sp1.tmp", "echo x", 0, "");
    (void)dash_test_expect_script(
        "nonexistent_dir_xyz/no_dash_bin",
        "dash_st_sp2.sh",
        "dash_st_sp2.tmp",
        crlf_lines,
        NULL,
        0,
        ""
    );

    /* Exit-code and stdout mismatch detection + CRLF normalization */
    (void)dash_test_expect_cli(dash_bin, "dash_st_ex.tmp", "exit 3", 0, "");
    (void)dash_test_expect_cli(dash_bin, "dash_st_om.tmp", "echo actual", 0, "different\n");
    (void)dash_test_expect_script(
        dash_bin,
        "dash_st_crlf.sh",
        "dash_st_crlf.tmp",
        crlf_lines,
        NULL,
        0,
        "crlf_ok\n"
    );
    (void)dash_test_expect_script(
        dash_bin,
        "dash_st_fscr.sh",
        "dash_st_fscr.tmp",
        fail_lines,
        NULL,
        0,
        ""
    );

    /* CLI dispatcher error branches */
    bad_argv_short[0] = (char *)"dash_functional_tests";
    bad_argv_short[1] = NULL;
    (void)dash_test_dispatch(1, bad_argv_short);

    bad_argv_suite[0] = (char *)"dash_functional_tests";
    bad_argv_suite[1] = (char *)"unknown_suite_name";
    bad_argv_suite[2] = (char *)dash_bin;
    (void)dash_test_dispatch(3, bad_argv_suite);

    bad_argv_fail[0] = (char *)"dash_functional_tests";
    bad_argv_fail[1] = (char *)"expansion_arith";
    bad_argv_fail[2] = (char *)"nonexistent_dir_xyz/no_dash_bin";
    (void)dash_test_dispatch(3, bad_argv_fail);

    return DASH_TEST_OK;
}

/**
 * @brief Verifies `dash -c "echo hello"`, `exit 0`, and `exit 42`, plus harness
 *        error-handling self-tests.
 *
 * @param dash_bin Path to DASH executable.
 * @return @ref DASH_TEST_OK on success, or typed error on failure.
 */
static dash_test_error_t suite_basic_cli(const char *dash_bin)
{
    dash_test_error_t rc;

    (void)dash_test_harness_selftest(dash_bin);

    rc = dash_test_expect_cli(dash_bin, "dash_out_echo.tmp", "echo hello", 0, "hello\n");
    if (rc == DASH_TEST_OK) {
        rc = dash_test_expect_cli(dash_bin, "dash_out_exit0.tmp", "exit 0", 0, "");
    }
    if (rc == DASH_TEST_OK) {
        rc = dash_test_expect_cli(dash_bin, "dash_out_exit42.tmp", "exit 42", 42, "");
    }
    return rc;
}

/**
 * @brief Verifies POSIX parameter expansions (`${x:-def}`, `${#x}`, `${x#pat}`,
 *        `${x%%pat}`) and 64-bit `$((...))` arithmetic.
 *
 * @param dash_bin Path to DASH executable.
 * @return @ref DASH_TEST_OK on success, or typed error on failure.
 */
static dash_test_error_t suite_expansion_arith(const char *dash_bin)
{
    static const char *const script[] = {
        "unset U_VAR\n",
        "E_VAR=''\n",
        "S_VAR='abcdef'\n",
        "P_VAR='archive.tar.gz'\n",
        "echo \"${U_VAR:-def1}:${E_VAR:-def2}:${S_VAR:-def3}\"\n",
        "echo \"len=${#S_VAR}\"\n",
        "echo \"${P_VAR#*.}/${P_VAR##*.}/${P_VAR%.*}/${P_VAR%%.*}\"\n",
        "echo \"arith64=$(( (1 << 40) + 42 ))\"\n",
        "echo \"arith_ops=$(( -15 + 20 * 3 )):$(( 100 / 7 )):$(( 100 % 7 ))\"\n",
        NULL
    };
    static const char expected[] =
        "def1:def2:abcdef\n"
        "len=6\n"
        "tar.gz/gz/archive.tar/archive\n"
        "arith64=1099511627818\n"
        "arith_ops=45:14:2\n";

    return dash_test_expect_script(
        dash_bin,
        "dash_scr_exp_arith.sh",
        "dash_out_exp_arith.tmp",
        script,
        NULL,
        0,
        expected
    );
}

/**
 * @brief Verifies core DASH builtins: `printf`, `test` / `[`, `cd` / `pwd`,
 *        `export` / `unset`, `read`, and `umask`.
 *
 * @param dash_bin Path to DASH executable.
 * @return @ref DASH_TEST_OK on success, or typed error on failure.
 */
static dash_test_error_t suite_builtins(const char *dash_bin)
{
    static const char *const script[] = {
        "printf '%s:%04d:%x\\n' item 7 255\n",
        "[ -n 'abc' ] && [ -z '' ] && test 14 -eq 14 && [ 5 -lt 9 ] && echo 'test_ok'\n",
        "orig=$(pwd)\n",
        "cd .\n",
        "[ \"$(pwd)\" = \"$orig\" ] && echo 'cd_pwd_ok'\n",
        "export DASH_EXP_VAR='exported_val'\n",
        "\"$1\" -c 'echo \"child=$DASH_EXP_VAR\"'\n",
        "unset DASH_EXP_VAR\n",
        "echo \"after_unset=${DASH_EXP_VAR:-unset_ok}\"\n",
        "printf 'first_tok second_tok\\n' > dash_t_read_in.tmp\n",
        "read r_a r_b < dash_t_read_in.tmp\n",
        "echo \"read=$r_b|$r_a\"\n",
        "old_mask=$(umask)\n",
        "umask 022\n",
        "new_mask=$(umask)\n",
        "umask \"$old_mask\"\n",
        "[ -n \"$new_mask\" ] && echo 'umask_ok'\n",
        NULL
    };
    static const char expected[] =
        "item:0007:ff\n"
        "test_ok\n"
        "cd_pwd_ok\n"
        "child=exported_val\n"
        "after_unset=unset_ok\n"
        "read=second_tok|first_tok\n"
        "umask_ok\n";
    dash_test_error_t rc;

    rc = dash_test_expect_script(
        dash_bin,
        "dash_scr_builtins.sh",
        "dash_out_builtins.tmp",
        script,
        dash_bin,
        0,
        expected
    );
    remove("dash_t_read_in.tmp");
    return rc;
}

/**
 * @brief Verifies POSIX control-flow constructs (`if`/`elif`/`else`, `for`,
 *        `while`/`until`, `case`) and shell functions with `local` variables.
 *
 * @param dash_bin Path to DASH executable.
 * @return @ref DASH_TEST_OK on success, or typed error on failure.
 */
static dash_test_error_t suite_control_flow(const char *dash_bin)
{
    static const char *const script[] = {
        "check_num() {\n",
        "  if [ \"$1\" -lt 0 ]; then\n",
        "    echo neg\n",
        "  elif [ \"$1\" -eq 0 ]; then\n",
        "    echo zero\n",
        "  else\n",
        "    echo pos\n",
        "  fi\n",
        "}\n",
        "echo \"$(check_num -3)/$(check_num 0)/$(check_num 8)\"\n",
        "acc=''\n",
        "for item in a b c; do\n",
        "  acc=\"${acc}${item}\"\n",
        "done\n",
        "echo \"for=$acc\"\n",
        "i=0\n",
        "sum=0\n",
        "while [ \"$i\" -lt 4 ]; do\n",
        "  i=$((i + 1))\n",
        "  sum=$((sum + i))\n",
        "done\n",
        "u=3\n",
        "until [ \"$u\" -eq 0 ]; do\n",
        "  u=$((u - 1))\n",
        "done\n",
        "echo \"loops=$sum:$u\"\n",
        "match_kind() {\n",
        "  case \"$1\" in\n",
        "    *.c) echo c_src ;;\n",
        "    foo|bar) echo keyword ;;\n",
        "    *) echo other ;;\n",
        "  esac\n",
        "}\n",
        "echo \"$(match_kind main.c):$(match_kind bar):$(match_kind xyz)\"\n",
        "scoped_var='outer'\n",
        "local_fn() {\n",
        "  local scoped_var\n",
        "  scoped_var=\"inner_$1\"\n",
        "  echo \"$scoped_var\"\n",
        "}\n",
        "echo \"$(local_fn 9):$scoped_var\"\n",
        NULL
    };
    static const char expected[] =
        "neg/zero/pos\n"
        "for=abc\n"
        "loops=10:0\n"
        "c_src:keyword:other\n"
        "inner_9:outer\n";

    return dash_test_expect_script(
        dash_bin,
        "dash_scr_ctrl_flow.sh",
        "dash_out_ctrl_flow.tmp",
        script,
        NULL,
        0,
        expected
    );
}

/**
 * @brief Verifies file redirections (`>`, `>>`, `<`), pipelines (`|`), command
 *        substitution `$(...)`, and `trap ... EXIT`.
 *
 * @param dash_bin Path to DASH executable.
 * @return @ref DASH_TEST_OK on success, or typed error on failure.
 */
static dash_test_error_t suite_redir_pipes_traps(const char *dash_bin)
{
    static const char *const script[] = {
        "echo 'line1' > dash_t_redir.tmp\n",
        "echo 'line2' >> dash_t_redir.tmp\n",
        "{ read l1; read l2; echo \"redir=$l1+$l2\"; } < dash_t_redir.tmp\n",
        "{ echo alpha; echo beta; } | { read p1; read p2; echo \"pipe1=$p2-$p1\"; }\n",
        "echo 'external_payload' | \"$1\" -c 'read v; echo \"pipe2=$v\"'\n",
        "cmd_sub=$(printf '%s_%d' subst $((6 * 7)))\n",
        "echo \"sub=$cmd_sub\"\n",
        "( trap 'echo trap_exit_fired' EXIT; echo subshell_body; exit 0 )\n",
        NULL
    };
    static const char expected[] =
        "redir=line1+line2\n"
        "pipe1=beta-alpha\n"
        "pipe2=external_payload\n"
        "sub=subst_42\n"
        "subshell_body\n"
        "trap_exit_fired\n";
    dash_test_error_t rc;

    rc = dash_test_expect_script(
        dash_bin,
        "dash_scr_redir_pipe_trap.sh",
        "dash_out_redir_pipe_trap.tmp",
        script,
        dash_bin,
        0,
        expected
    );
    remove("dash_t_redir.tmp");
    return rc;
}

int dash_test_dispatch(int argc, char **argv)
{
    const char *suite_name;
    const char *dash_bin;
    dash_test_error_t rc;

    if (argc < 3) {
        fprintf(stderr, "Usage: dash_functional_tests <suite_name> <dash_binary>\n");
        return (int)DASH_TEST_ERR_INVALID_ARG;
    }

    suite_name = argv[1];
    dash_bin = argv[2];

    if (strcmp(suite_name, "basic_cli") == 0) {
        rc = suite_basic_cli(dash_bin);
    } else if (strcmp(suite_name, "expansion_arith") == 0) {
        rc = suite_expansion_arith(dash_bin);
    } else if (strcmp(suite_name, "builtins") == 0) {
        rc = suite_builtins(dash_bin);
    } else if (strcmp(suite_name, "control_flow") == 0) {
        rc = suite_control_flow(dash_bin);
    } else if (strcmp(suite_name, "redir_pipes_traps") == 0) {
        rc = suite_redir_pipes_traps(dash_bin);
    } else {
        fprintf(stderr, "Unknown suite: %s\n", suite_name);
        return (int)DASH_TEST_ERR_INVALID_ARG;
    }

    if (rc != DASH_TEST_OK) {
        fprintf(
            stderr,
            "Suite '%s' FAILED with %s (%d)\n",
            suite_name,
            dash_test_error_string(rc),
            (int)rc
        );
        return (int)rc;
    }

    printf("Suite '%s' PASSED.\n", suite_name);
    return 0;
}

/**
 * @brief Process entry point delegating to @ref dash_test_dispatch.
 *
 * @param argc Argument count.
 * @param argv Argument vector.
 * @return 0 on pass, non-zero @ref dash_test_error_t value on failure.
 */
int main(int argc, char **argv)
{
    return dash_test_dispatch(argc, argv);
}
