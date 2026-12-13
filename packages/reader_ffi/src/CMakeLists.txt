# reader_ffi native build: libreader itself (native/libreader), nothing plugin-specific.
# Used by windows/CMakeLists.txt (Flutter desktop) and android/build.gradle (ticket 107).
cmake_minimum_required(VERSION 3.21)

project(reader_ffi_library LANGUAGES C)

# Where native/libreader is. This file normally sits at <repo>/packages/reader_ffi/src, but the Flutter
# Windows build reaches it through a junction (app/windows/flutter/ephemeral/.plugin_symlinks/reader_ffi)
# that CMake does not resolve, so fall back to walking up from the host project (app/windows -> <repo>).
set(READER_FFI_LIBREADER_DIR "" CACHE PATH "native/libreader source directory (auto-detected when empty)")
if(NOT READER_FFI_LIBREADER_DIR)
  get_filename_component(_dir "${CMAKE_CURRENT_LIST_DIR}" REALPATH)
  set(_candidates "${_dir}/../../../native/libreader")
  set(_dir "${CMAKE_SOURCE_DIR}")
  foreach(_i RANGE 4)
    list(APPEND _candidates "${_dir}/native/libreader")
    get_filename_component(_dir "${_dir}" DIRECTORY)
  endforeach()
  foreach(_c ${_candidates})
    if(EXISTS "${_c}/include/libreader.h")
      get_filename_component(READER_FFI_LIBREADER_DIR "${_c}" ABSOLUTE)
      break()
    endif()
  endforeach()
endif()
if(NOT EXISTS "${READER_FFI_LIBREADER_DIR}/include/libreader.h")
  message(FATAL_ERROR "reader_ffi: native/libreader not found; pass -DREADER_FFI_LIBREADER_DIR=<repo>/native/libreader")
endif()
add_subdirectory("${READER_FFI_LIBREADER_DIR}" "${CMAKE_CURRENT_BINARY_DIR}/libreader")

if(ANDROID)
  # Support Android 15 16k page size
  target_link_options(libreader PRIVATE "-Wl,-z,max-page-size=16384")
endif()
