# libreader — the C shim over MuPDF (contract: include/libreader.h, spec: docs/modules/libreader.md).
#
#   cmake -S native/libreader -B native/libreader/build -DLR_BUILD_TESTS=ON
#   cmake --build native/libreader/build --config Debug
#   ctest --test-dir native/libreader/build -C Debug --output-on-failure
#
# MuPDF comes prebuilt (git-ignored) from native/scripts/build_mupdf_{windows.ps1,android.sh}.
cmake_minimum_required(VERSION 3.21)
project(libreader LANGUAGES C)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)

option(LR_BUILD_TESTS "Build the C test executable and register it with CTest" OFF)
option(LR_ASAN "Build libreader and its tests with AddressSanitizer" OFF)

# Single-config generators (Ninja, Makefiles): default to Debug so we pick the matching MuPDF libs.
# Only when building libreader on its own; a parent project (reader_ffi) chooses its own build type.
get_property(LR_MULTI_CONFIG GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)
if(PROJECT_IS_TOP_LEVEL AND NOT LR_MULTI_CONFIG AND NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Debug CACHE STRING "Build type" FORCE)
endif()

get_filename_component(LR_REPO_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../.." ABSOLUTE)
set(LR_MUPDF_DIR "${LR_REPO_ROOT}/third_party/mupdf" CACHE PATH "MuPDF source tree (submodule)")
set(LR_MUPDF_PREBUILT_DIR "${LR_REPO_ROOT}/native/prebuilt" CACHE PATH "Root of the prebuilt MuPDF static libraries")

# --- Dart API DL (Dart_PostCObject_DL) ------------------------------------------------------------
# dart_api_dl.c and its headers ship with the Dart SDK inside Flutter (BSD-3). They are compiled from the SDK
# rather than vendored. Override LR_DART_SDK_INCLUDE_DIR to point at <dart-sdk>/include directly.
set(LR_DART_SDK_INCLUDE_DIR "" CACHE PATH "Dart SDK include directory (contains dart_api_dl.c)")
if(NOT LR_DART_SDK_INCLUDE_DIR)
  set(_lr_flutter_roots "")
  if(FLUTTER_ROOT)
    list(APPEND _lr_flutter_roots "${FLUTTER_ROOT}")
  endif()
  if(DEFINED ENV{FLUTTER_ROOT})
    list(APPEND _lr_flutter_roots "$ENV{FLUTTER_ROOT}")
  endif()
  find_program(LR_FLUTTER_EXECUTABLE NAMES flutter.bat flutter)
  if(LR_FLUTTER_EXECUTABLE)
    get_filename_component(_lr_flutter_exe "${LR_FLUTTER_EXECUTABLE}" REALPATH)
    get_filename_component(_lr_flutter_bin "${_lr_flutter_exe}" DIRECTORY)
    get_filename_component(_lr_flutter_root "${_lr_flutter_bin}/.." ABSOLUTE)
    list(APPEND _lr_flutter_roots "${_lr_flutter_root}")
  endif()
  foreach(_root ${_lr_flutter_roots})
    if(EXISTS "${_root}/bin/cache/dart-sdk/include/dart_api_dl.c")
      set(LR_DART_SDK_INCLUDE_DIR "${_root}/bin/cache/dart-sdk/include" CACHE PATH
          "Dart SDK include directory (contains dart_api_dl.c)" FORCE)
      break()
    endif()
  endforeach()
endif()
if(NOT EXISTS "${LR_DART_SDK_INCLUDE_DIR}/dart_api_dl.c")
  message(FATAL_ERROR "Dart SDK headers not found (need dart_api_dl.c). Put flutter on PATH, set FLUTTER_ROOT, "
                      "or pass -DLR_DART_SDK_INCLUDE_DIR=<flutter>/bin/cache/dart-sdk/include")
endif()

# libreader.dll / libreader.so (no extra "lib" prefix on Android).
add_library(libreader SHARED
  src/lr_error.c
  src/lr_platform.c
  src/lr_lib.c
  src/lr_doc.c
  src/lr_dart.c
  src/lr_render.c
  src/lr_text.c
  src/lr_find.c
  src/lr_fonts.c
  "${LR_DART_SDK_INCLUDE_DIR}/dart_api_dl.c"
)
set_target_properties(libreader PROPERTIES PREFIX "" C_VISIBILITY_PRESET hidden)
target_include_directories(libreader
  PUBLIC  "${CMAKE_CURRENT_SOURCE_DIR}/include"
  PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src" "${LR_MUPDF_DIR}/include" "${LR_DART_SDK_INCLUDE_DIR}")

if(MSVC)
  target_compile_options(libreader PRIVATE /W4 /wd4100 /wd4200 /D_CRT_SECURE_NO_WARNINGS)
  # Dart SDK source (not ours): casts void* to function pointers by design.
  set_source_files_properties("${LR_DART_SDK_INCLUDE_DIR}/dart_api_dl.c" PROPERTIES COMPILE_OPTIONS "/wd4152")
else()
  target_compile_options(libreader PRIVATE -Wall -Wextra -Wno-unused-parameter)
endif()

# Test builds export extra hooks (src/lr_test_api.h): a capture for posted messages instead of Dart, live
# allocation counters. The Dart posting path is compiled either way; only its destination differs.
if(LR_BUILD_TESTS)
  target_compile_definitions(libreader PRIVATE LR_TEST_POST)
endif()

if(WIN32)
  # Debug build of libreader links the Debug MuPDF libs (/MDd), everything else the Release ones (/MD).
  set(_lr_mupdf_cfg "$<IF:$<CONFIG:Debug>,Debug,Release>")
  set(_lr_mupdf_libdir "${LR_MUPDF_PREBUILT_DIR}/windows-x64/${_lr_mupdf_cfg}")
  if(LR_MULTI_CONFIG)
    set(_lr_needed_cfgs Debug Release)
  elseif(CMAKE_BUILD_TYPE STREQUAL "Debug")
    set(_lr_needed_cfgs Debug)
  else()
    set(_lr_needed_cfgs Release)
  endif()
  foreach(_cfg ${_lr_needed_cfgs})
    if(NOT EXISTS "${LR_MUPDF_PREBUILT_DIR}/windows-x64/${_cfg}/libmupdf.lib")
      message(FATAL_ERROR "MuPDF ${_cfg} libs not found under ${LR_MUPDF_PREBUILT_DIR}/windows-x64/${_cfg}. "
                          "Run: powershell -File native/scripts/build_mupdf_windows.ps1")
    endif()
  endforeach()
  foreach(_lib libmupdf libthirdparty libresources libharfbuzz libextract
               libleptonica libtesseract libzxing libmubarcode libpkcs7)
    target_link_libraries(libreader PRIVATE "${_lr_mupdf_libdir}/${_lib}.lib")
  endforeach()
elseif(ANDROID)
  # UNTESTED until ticket 107 (Android build of reader_ffi). harfbuzz/tesseract are C++.
  set(_lr_mupdf_libdir "${LR_MUPDF_PREBUILT_DIR}/android/${ANDROID_ABI}")
  if(NOT EXISTS "${_lr_mupdf_libdir}/libmupdf.a")
    message(FATAL_ERROR "MuPDF libs not found under ${_lr_mupdf_libdir}. Run: bash native/scripts/build_mupdf_android.sh")
  endif()
  target_link_libraries(libreader PRIVATE
    "${_lr_mupdf_libdir}/libmupdf.a" "${_lr_mupdf_libdir}/libmupdf-third.a" c++_static c++abi m log)
else()
  message(FATAL_ERROR "libreader: unsupported platform (Windows x64 and Android only)")
endif()

if(LR_ASAN)
  if(MSVC)
    target_compile_options(libreader PRIVATE /fsanitize=address)
    string(REPLACE "/RTC1" "" CMAKE_C_FLAGS_DEBUG "${CMAKE_C_FLAGS_DEBUG}")
  else()
    target_compile_options(libreader PRIVATE -fsanitize=address -fno-omit-frame-pointer)
    target_link_options(libreader PRIVATE -fsanitize=address)
  endif()
endif()

if(LR_BUILD_TESTS)
  enable_testing()
  add_subdirectory(tests)
endif()
