#[=======================================================================[.rst:
dash-windows
------------

Out-of-tree CMake build system for native Windows (MSVC / MSVC-Wine), DOS
(OpenWatcom), and POSIX host builds of upstream DASH (``v0.5.13.5``).

Architecture
^^^^^^^^^^^^

1. **Zero Upstream Modification & Zero Patching**: Upstream ``${DASH_SOURCE_DIR}``
   is read-only. No patch/diff files, no external patch-tool invocations,
   no CMake string/file replacement commands, and no in-tree
   ``CMakeLists.txt`` files are ever used.
2. **Out-of-Tree Host Bootstrap**: ``cmake/GenerateDashHeaders.cmake`` invokes
   ``cmake/GenerateDashTables.cmake`` to emit declarative ``configure.ac`` /
   ``mktokens`` / ``mkbuiltins`` tables and compiles DASH's host code generators
   (``mknodes``, ``mksyntax``, ``mksignames``, ``mkinit``) inside
   ``${CMAKE_BINARY_DIR}/dash_host_tools``.
3. **Delegated CST Source Lowering**: ``auto_win_msvc_transform_sources`` (from
   ``auto-win-msvc``) invokes ``cdd-c-transform`` out-of-tree to lower GNU C,
   C99, BSD, and POSIX shell constructs into ``${CMAKE_BINARY_DIR}/src_gen``.
4. **POSIX Runtime Layer**: Force-includes ``auto-win-msvc-configure.h`` and
   links ``auto-win-msvc`` for Win32/DOS-backed POSIX process, signal, terminal,
   directory, resource, and string APIs.
#]=======================================================================]

cmake_minimum_required(VERSION 3.24)
cmake_policy(SET CMP0135 NEW)
if(POLICY CMP0091)
    cmake_policy(SET CMP0091 NEW)
    set(CMAKE_POLICY_DEFAULT_CMP0091 NEW)
endif()
if(POLICY CMP0141)
    cmake_policy(SET CMP0141 NEW)
    set(CMAKE_POLICY_DEFAULT_CMP0141 NEW)
endif()

if((CMAKE_SYSTEM_NAME STREQUAL "Windows" OR CMAKE_SYSTEM_NAME STREQUAL "DOS") AND CMAKE_HOST_SYSTEM_NAME STREQUAL "Darwin")
    set(CMAKE_OSX_ARCHITECTURES "")
endif()
if(CMAKE_SYSTEM_NAME STREQUAL "Windows" AND CMAKE_HOST_SYSTEM_NAME STREQUAL "Darwin")
    set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)
endif()
if((CMAKE_SYSTEM_NAME STREQUAL "Windows" OR NOT CMAKE_HOST_WIN32) AND NOT DEFINED CMAKE_MSVC_DEBUG_INFORMATION_FORMAT)
    set(CMAKE_MSVC_DEBUG_INFORMATION_FORMAT "Embedded")
endif()
if(CMAKE_SYSTEM_NAME STREQUAL "Windows" AND NOT CMAKE_HOST_WIN32)
    list(APPEND CMAKE_TRY_COMPILE_PLATFORM_VARIABLES
        CMAKE_POLICY_DEFAULT_CMP0091
        CMAKE_POLICY_DEFAULT_CMP0141
        CMAKE_MSVC_DEBUG_INFORMATION_FORMAT
    )
endif()

project(dash-windows VERSION 0.5.13.5 LANGUAGES C)

if(CMAKE_C_COMPILER_ID MATCHES "Watcom")
    set(CMAKE_C_STANDARD 90)
else()
    set(CMAKE_C_STANDARD 99)
    set(CMAKE_C_STANDARD_REQUIRED ON)
endif()

set(DASH_VERSION "0.5.13.5")
set(AUTO_WIN_MSVC_GIT_TAG "master")

# Configure Embedded debug info & non-incremental linking under MSVC-Wine cross-compilation
if(MSVC AND (CMAKE_CROSSCOMPILING OR NOT CMAKE_HOST_WIN32))
    set(CMAKE_INCLUDE_SYSTEM_FLAG_C "-I")
    set(CMAKE_C_CL_SHOWINCLUDES_PREFIX "Note: including file: ")
    set(CMAKE_CL_SHOWINCLUDES_PREFIX "Note: including file: ")
    add_link_options(/MANIFEST:NO /INCREMENTAL:NO)
endif()

# ---------------------------------------------------------------------------
# 1. Resolve Pristine Upstream DASH Checkout (Read-Only)
# ---------------------------------------------------------------------------
if(NOT DEFINED DASH_SOURCE_DIR)
    if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/dash/src/main.c")
        set(DASH_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/dash")
    elseif(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/../dash/src/main.c")
        set(DASH_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../dash")
    else()
        set(DASH_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/dash")
    endif()
endif()
get_filename_component(DASH_SOURCE_DIR "${DASH_SOURCE_DIR}" ABSOLUTE)

include(FetchContent)
if(NOT EXISTS "${DASH_SOURCE_DIR}/src/main.c")
    FetchContent_Declare(
        dash_upstream
        GIT_REPOSITORY https://git.kernel.org/pub/scm/utils/dash/dash.git
        GIT_TAG v0.5.13.5
    )
    FetchContent_MakeAvailable(dash_upstream)
    set(DASH_SOURCE_DIR "${dash_upstream_SOURCE_DIR}")
endif()

if(EXISTS "${DASH_SOURCE_DIR}/CMakeLists.txt")
    message(FATAL_ERROR "Upstream DASH checkout at ${DASH_SOURCE_DIR} must remain pristine (unexpected CMakeLists.txt found)")
endif()

# ---------------------------------------------------------------------------
# 2. Resolve auto-win-msvc & Include AutoWinMsvcTransform.cmake
# ---------------------------------------------------------------------------
if(NOT TARGET auto-win-msvc)
    set(_default_awm_dir "")
    if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/auto-win-msvc/CMakeLists.txt")
        set(_default_awm_dir "${CMAKE_CURRENT_SOURCE_DIR}/auto-win-msvc")
    elseif(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/../auto-win-msvc/CMakeLists.txt")
        set(_default_awm_dir "${CMAKE_CURRENT_SOURCE_DIR}/../auto-win-msvc")
    endif()
    if(NOT "${_default_awm_dir}" STREQUAL "")
        get_filename_component(_default_awm_dir "${_default_awm_dir}" ABSOLUTE)
        if(NOT DEFINED FETCHCONTENT_SOURCE_DIR_AUTO_WIN_MSVC)
            set(FETCHCONTENT_SOURCE_DIR_AUTO_WIN_MSVC
                "${_default_awm_dir}"
                CACHE PATH "Local auto-win-msvc checkout"
            )
        endif()
        if(NOT DEFINED FETCHCONTENT_SOURCE_DIR_AUTO-WIN-MSVC)
            set(FETCHCONTENT_SOURCE_DIR_AUTO-WIN-MSVC
                "${_default_awm_dir}"
                CACHE PATH "Local auto-win-msvc checkout"
            )
        endif()
    endif()

    set(AUTO_WIN_MSVC_BUILD_TESTING OFF CACHE BOOL
        "Disable internal auto-win-msvc unit tests when consumed by dash-windows"
        FORCE
    )

    FetchContent_Declare(
        auto_win_msvc
        GIT_REPOSITORY https://github.com/SamuelMarks/auto-win-msvc.git
        GIT_TAG ${AUTO_WIN_MSVC_GIT_TAG}
        EXCLUDE_FROM_ALL
    )
    FetchContent_MakeAvailable(auto_win_msvc)
endif()

if(NOT DEFINED auto_win_msvc_SOURCE_DIR)
    if(DEFINED FETCHCONTENT_SOURCE_DIR_AUTO_WIN_MSVC)
        set(auto_win_msvc_SOURCE_DIR "${FETCHCONTENT_SOURCE_DIR_AUTO_WIN_MSVC}")
    endif()
endif()

include("${auto_win_msvc_SOURCE_DIR}/cmake/AutoWinMsvcTransform.cmake")
_auto_win_msvc_resolve_cdd_c_transform(_DASH_CDD_C_TRANSFORM)

# ---------------------------------------------------------------------------
# 3. Out-of-Tree Host Bootstrap & Header/Table Generation
# ---------------------------------------------------------------------------
set(DASH_CORE_SOURCES
    "${DASH_SOURCE_DIR}/src/alias.c"
    "${DASH_SOURCE_DIR}/src/arith_yacc.c"
    "${DASH_SOURCE_DIR}/src/arith_yylex.c"
    "${DASH_SOURCE_DIR}/src/cd.c"
    "${DASH_SOURCE_DIR}/src/error.c"
    "${DASH_SOURCE_DIR}/src/eval.c"
    "${DASH_SOURCE_DIR}/src/exec.c"
    "${DASH_SOURCE_DIR}/src/expand.c"
    "${DASH_SOURCE_DIR}/src/histedit.c"
    "${DASH_SOURCE_DIR}/src/input.c"
    "${DASH_SOURCE_DIR}/src/jobs.c"
    "${DASH_SOURCE_DIR}/src/mail.c"
    "${DASH_SOURCE_DIR}/src/main.c"
    "${DASH_SOURCE_DIR}/src/memalloc.c"
    "${DASH_SOURCE_DIR}/src/miscbltin.c"
    "${DASH_SOURCE_DIR}/src/mystring.c"
    "${DASH_SOURCE_DIR}/src/options.c"
    "${DASH_SOURCE_DIR}/src/output.c"
    "${DASH_SOURCE_DIR}/src/parser.c"
    "${DASH_SOURCE_DIR}/src/redir.c"
    "${DASH_SOURCE_DIR}/src/show.c"
    "${DASH_SOURCE_DIR}/src/system.c"
    "${DASH_SOURCE_DIR}/src/trap.c"
    "${DASH_SOURCE_DIR}/src/var.c"
    "${DASH_SOURCE_DIR}/src/bltin/printf.c"
    "${DASH_SOURCE_DIR}/src/bltin/test.c"
    "${DASH_SOURCE_DIR}/src/bltin/times.c"
)

set(DASH_GENERATED_DIR "${CMAKE_BINARY_DIR}/dash_generated")
set(DASH_HOST_TOOLS_DIR "${CMAKE_BINARY_DIR}/dash_host_tools")
set(DASH_TRANSFORM_DIR "${CMAKE_BINARY_DIR}/src_gen")

include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/GenerateDashHeaders.cmake")
dash_windows_generate_headers(
    DASH_SOURCE_DIR "${DASH_SOURCE_DIR}"
    GENERATED_DIR "${DASH_GENERATED_DIR}"
    HOST_TOOLS_DIR "${DASH_HOST_TOOLS_DIR}"
    CORE_SOURCES ${DASH_CORE_SOURCES}
    CDD_C_TRANSFORM "${_DASH_CDD_C_TRANSFORM}"
    POSIX_INCLUDES_DIR "${CMAKE_BINARY_DIR}/posix_includes"
    OUT_GENERATED_SOURCES DASH_GENERATED_SOURCES
    OUT_GENERATED_HEADERS DASH_GENERATED_HEADERS
)

# ---------------------------------------------------------------------------
# 4. Out-of-Tree cdd-c-transform Lowering (Delegated to auto-win-msvc)
# ---------------------------------------------------------------------------
auto_win_msvc_transform_sources(
    SOURCES
        ${DASH_CORE_SOURCES}
        ${DASH_GENERATED_SOURCES}
    INCLUDE_DIRS
        "${DASH_GENERATED_DIR}"
        "${DASH_SOURCE_DIR}/src"
        "${DASH_SOURCE_DIR}/src/bltin"
    SOURCE_ROOT "${DASH_SOURCE_DIR}"
    OUTPUT_DIR "${DASH_TRANSFORM_DIR}"
    OUTPUT_VAR DASH_TRANSFORMED_SOURCES
    TRANSFORM_HEADERS
)

# Synchronize generated headers into ${DASH_TRANSFORM_DIR} so any gitignored
# legacy build artifacts that might exist inside an upstream developer checkout
# can never shadow ${DASH_GENERATED_DIR} headers.
file(MAKE_DIRECTORY "${DASH_TRANSFORM_DIR}/src")
foreach(_gen_hdr_name config.h builtins.h nodes.h syntax.h token.h token_vars.h)
    if("${_gen_hdr_name}" STREQUAL "config.h")
        file(COPY_FILE
            "${DASH_GENERATED_DIR}/config.h"
            "${DASH_TRANSFORM_DIR}/config.h"
            ONLY_IF_DIFFERENT
        )
    else()
        file(COPY_FILE
            "${DASH_GENERATED_DIR}/${_gen_hdr_name}"
            "${DASH_TRANSFORM_DIR}/src/${_gen_hdr_name}"
            ONLY_IF_DIFFERENT
        )
    endif()
endforeach()

add_custom_target(dash_sync_generated_headers
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
        "${DASH_GENERATED_DIR}/config.h"
        "${DASH_TRANSFORM_DIR}/config.h"
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
        "${DASH_GENERATED_DIR}/builtins.h"
        "${DASH_GENERATED_DIR}/nodes.h"
        "${DASH_GENERATED_DIR}/syntax.h"
        "${DASH_GENERATED_DIR}/token.h"
        "${DASH_GENERATED_DIR}/token_vars.h"
        "${DASH_TRANSFORM_DIR}/src"
    COMMENT "Synchronizing out-of-tree generated DASH headers"
    VERBATIM
)

# ---------------------------------------------------------------------------
# 5. DASH Executable Target
# ---------------------------------------------------------------------------
add_executable(dash ${DASH_TRANSFORMED_SOURCES})
add_dependencies(dash dash_sync_generated_headers)

target_include_directories(dash BEFORE PRIVATE
    "${DASH_GENERATED_DIR}"
    "${DASH_TRANSFORM_DIR}/src"
    "${DASH_TRANSFORM_DIR}/src/bltin"
)

if(MSVC)
    target_compile_options(dash PRIVATE
        "/FI${DASH_GENERATED_DIR}/config.h"
        /FIauto-win-msvc-configure.h
        /W4
        /WX
    )
    target_compile_definitions(dash PRIVATE
        _CRT_SECURE_NO_WARNINGS
        _CRT_NONSTDC_NO_DEPRECATE
    )
elseif(CMAKE_C_COMPILER_ID MATCHES "Watcom")
    target_compile_options(dash PRIVATE
        "-fi=${DASH_GENERATED_DIR}/config.h"
        -fi=auto-win-msvc-configure.h
        -w4
        -wx
        -we
    )
else()
    target_include_directories(dash PRIVATE
        "${auto_win_msvc_SOURCE_DIR}/include"
        "${auto_win_msvc_SOURCE_DIR}/posix-strings/include"
    )
    target_compile_options(dash PRIVATE
        "SHELL:-include ${DASH_GENERATED_DIR}/config.h"
        "SHELL:-include auto-win-msvc-configure.h"
    )
endif()

target_compile_definitions(dash PRIVATE
    HAVE_CONFIG_H=1
    BSD=1
    SHELL=1
    SMALL=1
    WITH_LINENO=1
)

target_link_libraries(dash PRIVATE auto-win-msvc)

# ---------------------------------------------------------------------------
# 6. Install & CPack Packaging Rules
# ---------------------------------------------------------------------------
install(TARGETS dash RUNTIME DESTINATION bin)
if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/README.md")
    install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/README.md" DESTINATION .)
endif()
if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/LICENSE-APACHE")
    install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/LICENSE-APACHE" DESTINATION .)
endif()
if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/LICENSE-MIT")
    install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/LICENSE-MIT" DESTINATION .)
endif()
if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/LICENSE-CC0")
    install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/LICENSE-CC0" DESTINATION .)
endif()

if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/CPackConfig.cmake")
    include("${CMAKE_CURRENT_SOURCE_DIR}/CPackConfig.cmake")
endif()
if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/CPackSourceConfig.cmake")
    include("${CMAKE_CURRENT_SOURCE_DIR}/CPackSourceConfig.cmake")
endif()

# ---------------------------------------------------------------------------
# 7. CTest Functional & Upstream Immutability Suite
# ---------------------------------------------------------------------------
include(CTest)
if(BUILD_TESTING)
    add_executable(dash_functional_tests
        "${CMAKE_CURRENT_SOURCE_DIR}/tests/dash_test_main.c"
    )
    target_include_directories(dash_functional_tests PRIVATE
        "${CMAKE_CURRENT_SOURCE_DIR}/tests"
    )
    if(MSVC)
        target_compile_options(dash_functional_tests PRIVATE /W4 /WX)
        target_compile_definitions(dash_functional_tests PRIVATE _CRT_SECURE_NO_WARNINGS)
    elseif(CMAKE_C_COMPILER_ID MATCHES "Watcom")
        target_compile_options(dash_functional_tests PRIVATE -w4 -wx -we)
    else()
        target_compile_options(dash_functional_tests PRIVATE
            -std=c89
            -pedantic
            -Wall
            -Wextra
            -Werror
        )
        target_compile_definitions(dash_functional_tests PRIVATE _POSIX_C_SOURCE=200809L)
    endif()

    add_test(
        NAME test_upstream_immutability
        COMMAND "${CMAKE_COMMAND}"
            "-DDASH_SOURCE_DIR=${DASH_SOURCE_DIR}"
            -P "${CMAKE_CURRENT_SOURCE_DIR}/cmake/TestUpstreamImmutability.cmake"
    )
    add_test(
        NAME test_dash_cmake_tables
        COMMAND "${CMAKE_COMMAND}"
            -P "${CMAKE_CURRENT_SOURCE_DIR}/cmake/TestDashTables.cmake"
    )
    add_test(
        NAME test_dash_basic_cli
        COMMAND dash_functional_tests basic_cli $<TARGET_FILE:dash>
    )
    add_test(
        NAME test_dash_expansion_arith
        COMMAND dash_functional_tests expansion_arith $<TARGET_FILE:dash>
    )
    add_test(
        NAME test_dash_builtins
        COMMAND dash_functional_tests builtins $<TARGET_FILE:dash>
    )
    add_test(
        NAME test_dash_control_flow
        COMMAND dash_functional_tests control_flow $<TARGET_FILE:dash>
    )
    add_test(
        NAME test_dash_redir_pipes_traps
        COMMAND dash_functional_tests redir_pipes_traps $<TARGET_FILE:dash>
    )
endif()

include(CPack)
