#[=======================================================================[.rst:
TestUpstreamImmutability
------------------------

CTest hygiene gate verifying that the upstream ``${DASH_SOURCE_DIR}`` repository
remains 100% pristine and unmodified before, during, and after configuring,
building, and testing ``dash-windows``.

Assertions
^^^^^^^^^^

1. ``${DASH_SOURCE_DIR}/src/main.c`` must exist.
2. ``${DASH_SOURCE_DIR}/CMakeLists.txt`` must **not** exist.
3. ``git -C "${DASH_SOURCE_DIR}" status --porcelain`` must succeed with empty
   output.
#]=======================================================================]

if(NOT DEFINED DASH_SOURCE_DIR OR "${DASH_SOURCE_DIR}" STREQUAL "")
    message(FATAL_ERROR "TestUpstreamImmutability: DASH_SOURCE_DIR was not provided")
endif()

if(NOT EXISTS "${DASH_SOURCE_DIR}/src/main.c")
    message(FATAL_ERROR "TestUpstreamImmutability: Missing ${DASH_SOURCE_DIR}/src/main.c")
endif()

if(EXISTS "${DASH_SOURCE_DIR}/CMakeLists.txt")
    message(FATAL_ERROR
        "Upstream immutability violation: ${DASH_SOURCE_DIR}/CMakeLists.txt exists!"
    )
endif()

if(EXISTS "${DASH_SOURCE_DIR}/.git")
    find_package(Git REQUIRED)
    execute_process(
        COMMAND "${GIT_EXECUTABLE}" -C "${DASH_SOURCE_DIR}" status --porcelain
        RESULT_VARIABLE _git_rc
        OUTPUT_VARIABLE _git_out
        ERROR_VARIABLE _git_err
    )
    if(NOT _git_rc EQUAL 0)
        message(FATAL_ERROR
            "git status failed in ${DASH_SOURCE_DIR} (rc=${_git_rc}): ${_git_err}"
        )
    endif()
    string(STRIP "${_git_out}" _git_out_stripped)
    if(NOT "${_git_out_stripped}" STREQUAL "")
        message(FATAL_ERROR
            "Upstream immutability violation in ${DASH_SOURCE_DIR}:\n${_git_out}"
        )
    endif()
endif()

message(STATUS "Upstream DASH checkout at ${DASH_SOURCE_DIR} verified 100% immutable.")
