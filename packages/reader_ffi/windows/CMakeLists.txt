# Flutter Windows plugin build: compiles libreader.dll from native/libreader and bundles it with the app.
cmake_minimum_required(VERSION 3.21)

set(PROJECT_NAME "reader_ffi")
project(${PROJECT_NAME} LANGUAGES C CXX)

add_subdirectory("${CMAKE_CURRENT_SOURCE_DIR}/../src" "${CMAKE_CURRENT_BINARY_DIR}/shared")

# Absolute paths of the libraries bundled next to the app executable.
set(reader_ffi_bundled_libraries
  $<TARGET_FILE:libreader>
  PARENT_SCOPE
)
