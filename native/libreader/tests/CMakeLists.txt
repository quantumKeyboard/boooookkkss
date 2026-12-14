# C tests for libreader. Fixture expectations are generated from fixtures/expected.json at configure time.

set(LR_FIXTURES_DIR "${LR_REPO_ROOT}/fixtures")
set(_lr_expected "${LR_FIXTURES_DIR}/expected.json")
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${_lr_expected}")

# --- fixtures/expected.json -> lr_fixtures_gen.h -------------------------------------------------
file(READ "${_lr_expected}" _json)
string(JSON _count LENGTH "${_json}" files)
set(LR_FIXTURE_ROWS "")
if(_count GREATER 0)
  math(EXPR _last "${_count} - 1")
  foreach(_i RANGE ${_last})
    string(JSON _name MEMBER "${_json}" files ${_i})
    string(JSON _format GET "${_json}" files "${_name}" format)
    # Optional keys: -1 = "not stated in expected.json".
    string(JSON _htl ERROR_VARIABLE _err GET "${_json}" files "${_name}" has_text_layer)
    if(_err)
      set(_htl -1)
    elseif(_htl)
      set(_htl 1)
    else()
      set(_htl 0)
    endif()
    string(JSON _pages ERROR_VARIABLE _err GET "${_json}" files "${_name}" pages)
    if(_err)
      set(_pages -1)
    endif()
    string(JSON _expect_open ERROR_VARIABLE _err GET "${_json}" files "${_name}" expect_open)
    if(_err)
      set(_expect_open "ok")
    endif()
    string(JSON _password ERROR_VARIABLE _err GET "${_json}" files "${_name}" password)
    if(_err)
      set(_password_c "NULL")
    else()
      set(_password_c "\"${_password}\"")
    endif()
    # First phrase (ASCII, no quotes or backslashes in expected.json) or NULL.
    string(JSON _phrase ERROR_VARIABLE _err GET "${_json}" files "${_name}" phrases 0)
    if(_err)
      set(_phrase_c "NULL")
    else()
      set(_phrase_c "\"${_phrase}\"")
    endif()
    # Outline titles joined by '\n', or NULL.
    string(JSON _outline_n ERROR_VARIABLE _err LENGTH "${_json}" files "${_name}" outline)
    if(_err OR _outline_n EQUAL 0)
      set(_outline_c "NULL")
    else()
      set(_outline_c "\"")
      math(EXPR _olast "${_outline_n} - 1")
      foreach(_o RANGE ${_olast})
        string(JSON _title GET "${_json}" files "${_name}" outline ${_o})
        if(_o GREATER 0)
          string(APPEND _outline_c "\\n")
        endif()
        string(APPEND _outline_c "${_title}")
      endforeach()
      string(APPEND _outline_c "\"")
    endif()
    string(APPEND LR_FIXTURE_ROWS
      "  {\"${_name}\", \"${_format}\", ${_htl}, ${_pages}, \"${_expect_open}\", ${_password_c}, ${_phrase_c},"
      " ${_outline_c}},\n")
  endforeach()
endif()
set(LR_FIXTURE_COUNT ${_count})
configure_file(lr_fixtures_gen.h.in "${CMAKE_CURRENT_BINARY_DIR}/generated/lr_fixtures_gen.h" @ONLY)

# --- test executable -------------------------------------------------------------------------------
add_executable(lr_tests lr_tests.c lr_test_threads.c)
target_link_libraries(lr_tests PRIVATE libreader)
# lr_test_api.h (test-only exports) and the Dart SDK headers for decoding posted Dart_CObject messages.
target_include_directories(lr_tests PRIVATE "${CMAKE_CURRENT_BINARY_DIR}/generated"
  "${CMAKE_CURRENT_SOURCE_DIR}/../src" "${LR_DART_SDK_INCLUDE_DIR}")
set(_lr_tmp "${CMAKE_CURRENT_BINARY_DIR}/tmp")
file(MAKE_DIRECTORY "${_lr_tmp}")
target_compile_definitions(lr_tests PRIVATE
  LR_FIXTURES_DIR="${LR_FIXTURES_DIR}"
  LR_FONTS_DIR="${LR_REPO_ROOT}/packages/design_system/assets/fonts"
  LR_TEST_TMP_DIR="${_lr_tmp}"
  LR_TEST_POST
  _CRT_SECURE_NO_WARNINGS)
if(LR_ASAN)
  if(MSVC)
    target_compile_options(lr_tests PRIVATE /fsanitize=address)
  else()
    target_compile_options(lr_tests PRIVATE -fsanitize=address -fno-omit-frame-pointer)
    target_link_options(lr_tests PRIVATE -fsanitize=address)
  endif()
endif()
# The DLL must sit next to the exe or Windows cannot load it.
add_custom_command(TARGET lr_tests POST_BUILD
  COMMAND "${CMAKE_COMMAND}" -E copy_if_different "$<TARGET_FILE:libreader>" "$<TARGET_FILE_DIR:lr_tests>")

# --- lr_bench: measurements for ADR 0009 (not a test; never registered with CTest; run it in Release) ------------
add_executable(lr_bench EXCLUDE_FROM_ALL lr_bench.c lr_test_threads.c)
target_link_libraries(lr_bench PRIVATE libreader)
target_include_directories(lr_bench PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/../src" "${LR_DART_SDK_INCLUDE_DIR}")
target_compile_definitions(lr_bench PRIVATE LR_TEST_POST _CRT_SECURE_NO_WARNINGS)
if(WIN32)
  target_link_libraries(lr_bench PRIVATE psapi)
endif()
add_custom_command(TARGET lr_bench POST_BUILD
  COMMAND "${CMAKE_COMMAND}" -E copy_if_different "$<TARGET_FILE:libreader>" "$<TARGET_FILE_DIR:lr_bench>")

# One CTest entry per test case (names must match the table in lr_tests.c).
set(LR_TEST_CASES
  errors_before_init
  init_validates_arguments
  open_validates_arguments
  open_missing_file
  fixtures
  fixed_layout_pages_map_one_to_one
  reflowable_layout
  page_size_and_range
  garbage_inputs_do_not_crash
  text_file_opens_as_txt
  image_file_opens_as_image
  text_layer_probe_looks_past_blank_pages
  metadata_title_and_author
  last_error_is_thread_local
  shutdown_with_open_document
  parallel_documents
  shared_document_across_threads
  utf8_path
  render_tile_from_every_fixture
  render_tile_pixels
  relayout_invalidates_cached_pages
  invert_text_keeps_images
  cancel_queued_requests
  cancel_running_request
  render_tile_async_does_not_wait_for_document
  close_document_with_queued_renders
  shutdown_cancels_pending_renders
  shutdown_cancels_running_render
  page_cache_eviction
  render_tile_validates_arguments
  failed_post_frees_pixels
  render_cover_fits_the_box
  render_stress_threads
  open_does_not_layout_reflowable
  on_demand_layout_serves_cover_text_search_outline
  text_validates_arguments
  page_text_of_a_pdf
  reflowable_text_ignores_line_breaks
  page_text_rejects_layouts_that_change_content
  page_text_spells_chapter_text
  chapter_text_is_stable_across_layouts
  outline_validates_arguments
  outline_of_fixtures
  outline_targets_headings_in_epubs
  outline_of_a_pdf_targets_mid_page
  outline_of_an_epub_is_stable_across_layouts
  search_validates_arguments
  search_matches_chapter_text
  search_finds_fixture_phrases
  register_font_validates_arguments
  registered_font_changes_layout_not_text
)
foreach(_case ${LR_TEST_CASES})
  add_test(NAME lr.${_case} COMMAND lr_tests ${_case})
  set_tests_properties(lr.${_case} PROPERTIES TIMEOUT 300)
endforeach()
