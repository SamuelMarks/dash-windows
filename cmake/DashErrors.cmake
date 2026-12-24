#[=======================================================================[.rst:
DashErrors
----------

Unified typed error-code enumeration and structured error helpers for
``dash-windows`` CMake table generation and repository verification modules.

All fallible CMake table-generation functions percolate explicit
``(_out_err_code, _out_err_msg)`` pairs drawn from the single
``DASH_WINDOWS_ERROR_CODES`` enumeration rather than ad-hoc untyped strings.

Variables
^^^^^^^^^

``DASH_WINDOWS_ERROR_CODES``
  Canonical list of all valid ``dash-windows`` error code identifiers.

Commands
^^^^^^^^

.. command:: dash_error_is_valid_code

  Checks whether ``_code`` is a member of ``DASH_WINDOWS_ERROR_CODES``.

  Arguments:
    ``_code``
      Candidate error code identifier string to validate.
    ``_out_valid``
      Parent-scope variable set to ``TRUE`` if ``_code`` is registered in
      ``DASH_WINDOWS_ERROR_CODES``, or ``FALSE`` otherwise.

.. command:: dash_error_clear

  Resets an error state pair to ``("OK", "")``.

  Arguments:
    ``_out_code``
      Parent-scope variable set to ``"OK"``.
    ``_out_msg``
      Parent-scope variable set to ``""``.

.. command:: dash_error_format

  Formats a typed ``"[<CODE>] <detail>"`` diagnostic string, coercing any
  unregistered code to ``INVALID_ERROR_CODE``.

  Arguments:
    ``_code``
      Error code identifier from ``DASH_WINDOWS_ERROR_CODES``.
    ``_detail``
      Human-readable diagnostic detail message.
    ``_out_formatted``
      Parent-scope variable receiving the formatted diagnostic string.

.. command:: dash_error_set

  Populates ``(_out_code, _out_msg)`` with a validated error code and formatted
  diagnostic string, coercing unknown codes to ``INVALID_ERROR_CODE``.

  Arguments:
    ``_code``
      Error code identifier from ``DASH_WINDOWS_ERROR_CODES``.
    ``_detail``
      Human-readable diagnostic detail message.
    ``_out_code``
      Parent-scope variable receiving the validated error code identifier.
    ``_out_msg``
      Parent-scope variable receiving the formatted diagnostic string.

.. command:: dash_error_raise_if_failed

  Raises ``message(FATAL_ERROR ...)`` when ``_code`` is not ``"OK"``.

  Arguments:
    ``_code``
      Active error code identifier to check.
    ``_msg``
      Formatted diagnostic string emitted on failure.
#]=======================================================================]

include_guard(GLOBAL)

set(DASH_WINDOWS_ERROR_CODES
    "OK"
    "INVALID_ERROR_CODE"
    "MISSING_REQUIRED_FILE"
    "TOKEN_PARSE_ERROR"
    "BUILTINS_PARSE_ERROR"
    "FORBIDDEN_PATCH_FILE"
    "FORBIDDEN_PATCH_COMMAND"
    "FORBIDDEN_CMAKE_STRING_FILE_REPLACE"
    "FORBIDDEN_PYTHON_STRING_REPLACE"
    "FORBIDDEN_C_SOURCE_FILE"
    "FORBIDDEN_INLINE_C_POLYFILL"
    "PINNED_AUTO_WIN_MSVC"
    "MISSING_EXCLUDE_FROM_ALL"
    "MISSING_AUTO_WIN_MSVC_DELEGATION"
    "WORKFLOW_CMD_ERROR_PROPAGATION"
    "HOST_BOOTSTRAP_MACRO_LEAK"
    "MISSING_MKINIT_PRERENAME_CLEAN"
    "UNDOCUMENTED_CMAKE_MODULE"
    "UNDOCUMENTED_CMAKE_FUNCTION"
)

function(dash_error_is_valid_code _code _out_valid)
    list(FIND DASH_WINDOWS_ERROR_CODES "${_code}" _found_idx)
    if(_found_idx EQUAL -1)
        set(${_out_valid} FALSE PARENT_SCOPE)
    else()
        set(${_out_valid} TRUE PARENT_SCOPE)
    endif()
endfunction()

function(dash_error_clear _out_code _out_msg)
    set(${_out_code} "OK" PARENT_SCOPE)
    set(${_out_msg} "" PARENT_SCOPE)
endfunction()

function(dash_error_format _code _detail _out_formatted)
    dash_error_is_valid_code("${_code}" _is_valid)
    if(_is_valid)
        set(${_out_formatted} "[${_code}] ${_detail}" PARENT_SCOPE)
    else()
        set(${_out_formatted}
            "[INVALID_ERROR_CODE] Unknown error code '${_code}': ${_detail}"
            PARENT_SCOPE
        )
    endif()
endfunction()

function(dash_error_set _code _detail _out_code _out_msg)
    dash_error_is_valid_code("${_code}" _is_valid)
    dash_error_format("${_code}" "${_detail}" _formatted)
    if(_is_valid)
        set(${_out_code} "${_code}" PARENT_SCOPE)
    else()
        set(${_out_code} "INVALID_ERROR_CODE" PARENT_SCOPE)
    endif()
    set(${_out_msg} "${_formatted}" PARENT_SCOPE)
endfunction()

function(dash_error_raise_if_failed _code _msg)
    if(NOT "${_code}" STREQUAL "OK")
        message(FATAL_ERROR "${_msg}")
    endif()
endfunction()
