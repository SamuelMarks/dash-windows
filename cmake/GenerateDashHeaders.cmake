#[=======================================================================[.rst:
GenerateDashHeaders
-------------------

Out-of-tree bootstrap and code-generation module for ``dash-windows``.

This module populates ``${CMAKE_BINARY_DIR}/dash_generated`` and compiles
DASH's native host bootstrap generators inside
``${CMAKE_BINARY_DIR}/dash_host_tools`` without writing any files into or
applying any patches to the upstream ``${DASH_SOURCE_DIR}`` checkout, and
without performing any CMake string/file replacement or source-rewriting
commands. All C lowering and Windows/DOS POSIX polyfills are delegated to
``auto-win-msvc`` and ``cdd-c``.

Generated Headers and Translation Units
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

All generated files are emitted strictly under ``GENERATED_DIR``
(default ``${CMAKE_BINARY_DIR}/dash_generated``):

* ``config.h`` — Declarative Autoconf configuration header matching upstream
  DASH ``configure.ac`` (emitted by ``cmake/GenerateDashTables.cmake``).
* ``builtins.def``, ``builtins.h``, ``builtins.c`` — Generated out-of-tree from
  ``${DASH_SOURCE_DIR}/src/builtins.def.in`` (faithful to ``mkbuiltins``).
* ``token.h``, ``token_vars.h`` — Generated out-of-tree from
  ``${DASH_SOURCE_DIR}/src/mktokens`` (faithful to ``mktokens``).
* ``nodes.h``, ``nodes.c`` — Generated out-of-tree by the host-compiled
  ``mknodes`` binary from ``nodetypes`` and ``nodes.c.pat`` without post-patching.
* ``syntax.h``, ``syntax.c`` — Generated out-of-tree by the host-compiled
  ``mksyntax`` binary.
* ``signames.c`` — Generated out-of-tree by the host-compiled ``mksignames``
  binary.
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

  Arguments:
    ``DASH_SOURCE_DIR``
      Absolute path to the pristine, read-only upstream DASH source tree.
    ``GENERATED_DIR``
      Out-of-tree destination directory for generated headers and C tables.
    ``HOST_TOOLS_DIR``
      Out-of-tree build directory for host bootstrap binaries.
    ``CORE_SOURCES``
      List of upstream DASH C translation units scanned by ``mkinit``.
    ``CDD_C_TRANSFORM``
      Optional path to the host ``cdd-c-transform`` executable used to lower
      ``mkinit.c`` when configuring on a native Windows host.
    ``POSIX_INCLUDES_DIR``
      Optional path to staged ``auto-win-msvc`` headers for Windows host tools.
    ``OUT_GENERATED_SOURCES``
      Parent-scope variable receiving generated ``.c`` file paths.
    ``OUT_GENERATED_HEADERS``
      Parent-scope variable receiving generated ``.h`` file paths.
#]=======================================================================]

include_guard(GLOBAL)

include("${CMAKE_CURRENT_LIST_DIR}/GenerateDashTables.cmake")

#[=======================================================================[.rst:
.. command:: _dash_windows_find_host_tool

  Locates a compiled DASH host bootstrap tool executable under ``${_bld_dir}``.

  Arguments:
    ``_bld_dir``
      Host tools CMake build directory to search.
    ``_tool_name``
      Executable stem name (e.g. ``mknodes``, ``mksyntax``, ``mksignames``, ``mkinit``).
    ``_out_var``
      Parent-scope variable receiving the resolved executable path.
#]=======================================================================]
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

    # 1. Prepare host mkinit source (pristine on POSIX hosts; cdd-c-transformed on native Win32 MSVC host)
    set(_mkinit_src "${DASH_GEN_DASH_SOURCE_DIR}/src/mkinit.c")
    set(_mkinit_extra_inc "")
    set(_mksignames_extra_inc "")
    if((CMAKE_HOST_WIN32 OR CMAKE_SYSTEM_NAME STREQUAL "Windows" OR CMAKE_SYSTEM_NAME STREQUAL "DOS") AND DASH_GEN_POSIX_INCLUDES_DIR)
        set(_mksignames_extra_inc "${DASH_GEN_POSIX_INCLUDES_DIR}")
    endif()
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

    # 2. Emit declarative config.h, token.h, token_vars.h, builtins.{def,c,h}, and host CMakeLists.txt
    set(_mksyntax_inc_dir "${DASH_GEN_HOST_TOOLS_DIR}/mksyntax_inc")
    dash_tables_generate_all(
        "${DASH_GEN_DASH_SOURCE_DIR}"
        "${DASH_GEN_GENERATED_DIR}"
        "${DASH_GEN_HOST_TOOLS_DIR}/src"
        "${CMAKE_SYSTEM_NAME}"
        "${_mkinit_src}"
        "${_mksyntax_inc_dir}"
        "${_mksignames_extra_inc}"
        "${_mkinit_extra_inc}"
        _gen_tables_ec
        _gen_tables_em
    )
    dash_error_raise_if_failed("${_gen_tables_ec}" "${_gen_tables_em}")

    # Stage parser.h + freshly generated token.h for mksyntax
    file(MAKE_DIRECTORY "${_mksyntax_inc_dir}")
    file(COPY_FILE "${DASH_GEN_DASH_SOURCE_DIR}/src/parser.h" "${_mksyntax_inc_dir}/parser.h" ONLY_IF_DIFFERENT)
    file(COPY_FILE "${DASH_GEN_GENERATED_DIR}/token.h" "${_mksyntax_inc_dir}/token.h" ONLY_IF_DIFFERENT)

    # 3. Configure & compile DASH host bootstrap tools using the native host compiler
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

    file(REMOVE
        "${DASH_GEN_GENERATED_DIR}/init.c"
        "${DASH_GEN_GENERATED_DIR}/init.c.new"
    )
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
