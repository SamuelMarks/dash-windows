/**
 * @file dash_test_harness.h
 * @brief Unified typed error enum and cross-platform C89 test harness API for
 *        verifying out-of-tree DASH builds on Windows (MSVC/Wine) and POSIX.
 */

#ifndef DASH_WINDOWS_TEST_HARNESS_H
#define DASH_WINDOWS_TEST_HARNESS_H

#include <stddef.h>

/**
 * @brief Unified typed error codes for the DASH functional test harness.
 */
typedef enum dash_test_error_e {
    /** @brief Operation succeeded and all assertions passed. */
    DASH_TEST_OK = 0,
    /** @brief Null pointer or malformed CLI argument supplied. */
    DASH_TEST_ERR_INVALID_ARG = 1,
    /** @brief Temporary script or stdout capture file I/O failed. */
    DASH_TEST_ERR_IO = 2,
    /** @brief Spawning or waiting on the DASH child process failed. */
    DASH_TEST_ERR_SPAWN = 3,
    /** @brief Child DASH exit status differed from expected code. */
    DASH_TEST_ERR_EXIT_CODE = 4,
    /** @brief Captured stdout differed from expected normalized string. */
    DASH_TEST_ERR_OUTPUT_MISMATCH = 5
} dash_test_error_t;

/**
 * @brief Captured result of executing a DASH child process.
 */
typedef struct dash_test_result_s {
    /** @brief Child process exit code (0..255). */
    int exit_code;
    /** @brief Normalized LF-terminated stdout text buffer. */
    char output[4096];
} dash_test_result_t;

/**
 * @brief Converts a @ref dash_test_error_t value into a human-readable string.
 *
 * @param err Error code to format.
 * @return Constant NUL-terminated description string (never NULL).
 */
const char *dash_test_error_string(dash_test_error_t err);

/**
 * @brief Executes `dash -c <command>` and captures normalized stdout and exit
 *        status without invoking an intermediate host shell.
 *
 * @param dash_bin Path to the compiled `dash` or `dash.exe` binary.
 * @param out_file Temporary capture file path for child stdout.
 * @param command Shell command string passed after `-c`.
 * @param out_result Output structure populated on success.
 * @return @ref DASH_TEST_OK on successful process execution, or a typed error.
 */
dash_test_error_t dash_test_run_cli(
    const char *dash_bin,
    const char *out_file,
    const char *command,
    dash_test_result_t *out_result
);

/**
 * @brief Writes a NULL-terminated array of script lines to `script_file`,
 *        executes `dash <script_file> [extra_arg]`, captures normalized stdout
 *        into `out_file`, and cleans up both temporary files.
 *
 * @param dash_bin Path to the compiled `dash` or `dash.exe` binary.
 * @param script_file Temporary `.sh` script file path to write.
 * @param out_file Temporary capture file path for child stdout.
 * @param lines NULL-terminated array of script line strings.
 * @param extra_arg Optional `$1` argument passed to the script (may be NULL).
 * @param out_result Output structure populated on success.
 * @return @ref DASH_TEST_OK on successful process execution, or a typed error.
 */
dash_test_error_t dash_test_run_script(
    const char *dash_bin,
    const char *script_file,
    const char *out_file,
    const char *const *lines,
    const char *extra_arg,
    dash_test_result_t *out_result
);

/**
 * @brief Runs `dash -c <command>` and asserts both exit code and exact stdout.
 *
 * @param dash_bin Path to the compiled `dash` or `dash.exe` binary.
 * @param out_file Temporary capture file path for child stdout.
 * @param command Shell command string passed after `-c`.
 * @param expected_exit Expected child process exit status.
 * @param expected_output Expected LF-normalized stdout string.
 * @return @ref DASH_TEST_OK when exit code and output match, else typed error.
 */
dash_test_error_t dash_test_expect_cli(
    const char *dash_bin,
    const char *out_file,
    const char *command,
    int expected_exit,
    const char *expected_output
);

/**
 * @brief Runs a multi-line script and asserts both exit code and exact stdout.
 *
 * @param dash_bin Path to the compiled `dash` or `dash.exe` binary.
 * @param script_file Temporary `.sh` script file path to write.
 * @param out_file Temporary capture file path for child stdout.
 * @param lines NULL-terminated array of script line strings.
 * @param extra_arg Optional `$1` argument passed to the script (may be NULL).
 * @param expected_exit Expected child process exit status.
 * @param expected_output Expected LF-normalized stdout string.
 * @return @ref DASH_TEST_OK when exit code and output match, else typed error.
 */
dash_test_error_t dash_test_expect_script(
    const char *dash_bin,
    const char *script_file,
    const char *out_file,
    const char *const *lines,
    const char *extra_arg,
    int expected_exit,
    const char *expected_output
);

/**
 * @brief Dispatches a named functional test suite.
 *
 * @param argc Argument count (expects 3: `<prog> <suite_name> <dash_binary>`).
 * @param argv Argument vector.
 * @return 0 on pass, or non-zero @ref dash_test_error_t code on failure.
 */
int dash_test_dispatch(int argc, char **argv);

#endif /* DASH_WINDOWS_TEST_HARNESS_H */
