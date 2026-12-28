# Checks what nano_discover_tests registered in this directory, and how a
# grouped run with a failing case reports it. Run by CTest as CheckDiscovery.

set(errors "")

macro(report message_text)
    string(APPEND errors "\n  ${message_text}")
endmacro()

execute_process(
    COMMAND "${CTEST_COMMAND}" --test-dir "${TEST_DIR}" --show-only=json-v1
    OUTPUT_VARIABLE json
    RESULT_VARIABLE result
)

if(NOT result EQUAL 0)
    message(FATAL_ERROR "ctest --show-only failed in ${TEST_DIR}")
endif()

function(json_array_as_text json_array out_var)
    set(text "")
    string(JSON length LENGTH "${json_array}")

    foreach(i RANGE 1 ${length})
        math(EXPR index "${i} - 1")
        string(JSON element GET "${json_array}" ${index})
        string(APPEND text " ${element}")
    endforeach()

    string(STRIP "${text}" text)
    set(${out_var} "${text}" PARENT_SCOPE)
endfunction()

set(names "")
string(JSON test_count LENGTH "${json}" tests)

foreach(i RANGE 1 ${test_count})
    math(EXPR index "${i} - 1")
    string(JSON name GET "${json}" tests ${index} name)
    string(JSON command GET "${json}" tests ${index} command)
    string(JSON properties GET "${json}" tests ${index} properties)

    string(JSON command_length LENGTH "${command}")
    set(arguments_text "")

    foreach(argument_index RANGE 1 ${command_length})
        if(argument_index LESS command_length)
            string(JSON argument GET "${command}" ${argument_index})
            string(APPEND arguments_text " ${argument}")
        endif()
    endforeach()

    string(STRIP "${arguments_text}" arguments_text)

    string(MAKE_C_IDENTIFIER "${name}" key)
    list(APPEND names "${name}")
    set("arguments_${key}" "${arguments_text}")
    set("properties_${key}" "${properties}")
endforeach()

function(arguments_of test_name out_var)
    string(MAKE_C_IDENTIFIER "${test_name}" key)
    set(${out_var} "${arguments_${key}}" PARENT_SCOPE)
endfunction()

function(property_of test_name property out_var)
    set(value "")
    string(MAKE_C_IDENTIFIER "${test_name}" key)
    set(properties "${properties_${key}}")
    string(JSON count LENGTH "${properties}")

    foreach(i RANGE 1 ${count})
        math(EXPR index "${i} - 1")
        string(JSON property_name GET "${properties}" ${index} name)

        if(property_name STREQUAL property)
            string(JSON type TYPE "${properties}" ${index} value)
            string(JSON value GET "${properties}" ${index} value)

            if(type STREQUAL "ARRAY")
                json_array_as_text("${value}" value)
            endif()
        endif()
    endforeach()

    set(${out_var} "${value}" PARENT_SCOPE)
endfunction()

function(entries_with_prefix prefix out_var)
    set(matching "")

    foreach(name IN LISTS names)
        string(FIND "${name}" "${prefix}" position)

        if(position EQUAL 0)
            string(APPEND matching " ${name}")
        endif()
    endforeach()

    string(STRIP "${matching}" matching)
    set(${out_var} "${matching}" PARENT_SCOPE)
endfunction()

# PREFIX: one entry per first segment, in registration order.
entries_with_prefix("Prefix:" prefix_entries)

if(NOT prefix_entries STREQUAL "Prefix:Alpha Prefix:AlphaBeta Prefix:Beta")
    report("PREFIX entries are Alpha, AlphaBeta, Beta, got '${prefix_entries}'")
endif()

arguments_of("Prefix:Alpha" alpha_arguments)

if(NOT alpha_arguments STREQUAL "--test-group Alpha")
    report("Prefix:Alpha runs '${alpha_arguments}'")
endif()

arguments_of("Prefix:AlphaBeta" alpha_beta_arguments)

if(NOT alpha_beta_arguments STREQUAL "--test-group AlphaBeta")
    report("Prefix:AlphaBeta runs '${alpha_beta_arguments}'")
endif()

string(REPLACE " " ";" prefix_entry_list "${prefix_entries}")

foreach(entry IN LISTS prefix_entry_list)
    property_of("${entry}" LABELS labels)
    property_of("${entry}" RESOURCE_LOCK locks)

    if(NOT labels STREQUAL "grouped")
        report("${entry} has LABELS '${labels}', expected 'grouped'")
    endif()

    if(NOT locks STREQUAL "lockA lockB")
        report("${entry} has RESOURCE_LOCK '${locks}', expected 'lockA lockB'")
    endif()
endforeach()

# EXECUTABLE: one entry named after the target, with no filter.
entries_with_prefix("Whole:" whole_entries)

if(NOT whole_entries STREQUAL "Whole:GroupedWhole")
    report("EXECUTABLE entry is Whole:GroupedWhole, got '${whole_entries}'")
endif()

arguments_of("Whole:GroupedWhole" whole_arguments)

if(NOT whole_arguments STREQUAL "")
    report("Whole:GroupedWhole runs '${whole_arguments}'")
endif()

property_of("Whole:GroupedWhole" LABELS whole_labels)

if(NOT whole_labels STREQUAL "whole")
    report("Whole:GroupedWhole has LABELS '${whole_labels}', expected 'whole'")
endif()

# CASE, the default: one entry per case, as before.
entries_with_prefix("Case:" case_entries)
string(REPLACE " " ";" case_entry_list "${case_entries}")
list(LENGTH case_entry_list case_count)

if(NOT case_count EQUAL 5)
    report("CASE registers 5 entries, got '${case_entries}'")
endif()

arguments_of("Case:Alpha/sub/two" case_arguments)

if(NOT case_arguments STREQUAL "--test Alpha/sub/two")
    report("Case:Alpha/sub/two runs '${case_arguments}'")
endif()

# Untagged executables get no LABELS beyond those in PROPERTIES.
foreach(entry IN LISTS case_entry_list)
    string(MAKE_C_IDENTIFIER "${entry}" key)
    string(FIND "${properties_${key}}" "LABELS" position)

    if(NOT position EQUAL -1)
        report("${entry} has LABELS: ${properties_${key}}")
    endif()
endforeach()

# Labels: C++ tags, TAG ... MATCHING and NIGHTLY_MATCHING patterns, merged
# without duplicates with each other and with LABELS from PROPERTIES. A group
# whose cases carry different labels is registered case by case.
function(labels_of test_name out_var)
    property_of("${test_name}" LABELS labels)
    string(REPLACE " " ";" labels "${labels}")
    list(SORT labels)
    list(JOIN labels " " labels)
    set(${out_var} "${labels}" PARENT_SCOPE)
endfunction()

# Each item is "entry|arguments|sorted labels"; an entry prefix's expected
# items are all of its entries, in order.
set(expected_tagged
    "TagCase:Plain/one|--test Plain/one|"
    "TagCase:Plain/two|--test Plain/two|"
    "TagCase:Uniform/one|--test Uniform/one|nightly"
    "TagCase:Uniform/Slow/two|--test Uniform/Slow/two|nightly"
    "TagCase:Mixed/fast|--test Mixed/fast|"
    "TagCase:Mixed/Huge|--test Mixed/Huge|nightly"
    "TagCase:Render/shader|--test Render/shader|gpu"
    "TagCase:Render/huge|--test Render/huge|gpu nightly"
    "TagCase:Spaced name|--test Spaced name|slow spaced"
    "TagPrefix:Plain|--test-group Plain|gpu tagged"
    "TagPrefix:Uniform|--test-group Uniform|gpu nightly tagged"
    "TagPrefix:Mixed/fast|--test Mixed/fast|gpu tagged"
    "TagPrefix:Mixed/Huge|--test Mixed/Huge|gpu nightly tagged"
    "TagPrefix:Render/shader|--test Render/shader|gpu tagged"
    "TagPrefix:Render/huge|--test Render/huge|gpu nightly tagged"
    "TagPrefix:Spaced name|--test-group Spaced name|gpu slow tagged"
    "TagWhole:Plain/one|--test Plain/one|"
    "TagWhole:Plain/two|--test Plain/two|"
    "TagWhole:Uniform/one|--test Uniform/one|nightly"
    "TagWhole:Uniform/Slow/two|--test Uniform/Slow/two|nightly"
    "TagWhole:Mixed/fast|--test Mixed/fast|"
    "TagWhole:Mixed/Huge|--test Mixed/Huge|nightly"
    "TagWhole:Render/shader|--test Render/shader|gpu"
    "TagWhole:Render/huge|--test Render/huge|gpu nightly"
    "TagWhole:Spaced name|--test Spaced name|slow"
    "NightlyWhole:NightlyWhole||nightly")

set(expected_entries_TagCase "")
set(expected_entries_TagPrefix "")
set(expected_entries_TagWhole "")
set(expected_entries_NightlyWhole "")
set(expected_nightly "")
set(expected_not_nightly "")

foreach(expected IN LISTS expected_tagged)
    if(NOT expected MATCHES "^(([A-Za-z]+):[^|]*)\\|([^|]*)\\|(.*)$")
        message(FATAL_ERROR "bad expectation '${expected}'")
    endif()

    set(entry "${CMAKE_MATCH_1}")
    set(entry_prefix "${CMAKE_MATCH_2}")
    set(expected_arguments "${CMAKE_MATCH_3}")
    set(expected_labels "${CMAKE_MATCH_4}")
    string(APPEND expected_entries_${entry_prefix} " ${entry}")

    if(expected_labels MATCHES "nightly")
        string(APPEND expected_nightly " ${entry}")
    else()
        string(APPEND expected_not_nightly " ${entry}")
    endif()

    arguments_of("${entry}" arguments)
    labels_of("${entry}" labels)

    if(NOT arguments STREQUAL expected_arguments)
        report("${entry} runs '${arguments}', expected '${expected_arguments}'")
    endif()

    if(NOT labels STREQUAL expected_labels)
        report("${entry} has LABELS '${labels}', expected '${expected_labels}'")
    endif()
endforeach()

foreach(entry_prefix IN ITEMS TagCase TagPrefix TagWhole NightlyWhole)
    entries_with_prefix("${entry_prefix}:" entries)
    string(STRIP "${expected_entries_${entry_prefix}}" expected_entries)

    if(NOT entries STREQUAL expected_entries)
        report("${entry_prefix} entries are '${entries}', "
            "expected '${expected_entries}'")
    endif()
endforeach()

property_of("TagPrefix:Mixed/fast" TIMEOUT timeout)

if(NOT timeout MATCHES "^100(\\.0*)?$")
    report("TagPrefix:Mixed/fast has TIMEOUT '${timeout}', expected 100")
endif()

# ctest -L / -LE nightly select the tagged entries, and only those.
foreach(selection IN ITEMS "-L|expected_nightly" "-LE|expected_not_nightly")
    string(REPLACE "|" ";" selection "${selection}")
    list(GET selection 0 option)
    list(GET selection 1 expected_var)

    execute_process(
        COMMAND "${CTEST_COMMAND}" --test-dir "${TEST_DIR}"
            --show-only=json-v1 ${option} nightly
        OUTPUT_VARIABLE selected_json
        RESULT_VARIABLE result
    )

    if(NOT result EQUAL 0)
        report("ctest ${option} nightly failed")
        continue()
    endif()

    set(selected "")
    string(JSON selected_count LENGTH "${selected_json}" tests)

    if(selected_count GREATER 0)
        math(EXPR last_selected "${selected_count} - 1")

        foreach(index RANGE ${last_selected})
            string(JSON name GET "${selected_json}" tests ${index} name)

            if(name MATCHES "^(TagCase|TagPrefix|TagWhole|NightlyWhole):")
                string(APPEND selected " ${name}")
            endif()
        endforeach()
    endif()

    string(STRIP "${selected}" selected)
    string(STRIP "${${expected_var}}" expected_selection)

    if(NOT selected STREQUAL expected_selection)
        report("ctest ${option} nightly selects '${selected}', "
            "expected '${expected_selection}'")
    endif()
endforeach()

# An executable that ignores --with-tags lists names without a tab: its
# cases are untagged, but still get the labels of the patterns they match.
foreach(old_mode IN ITEMS CASE PREFIX)
    set(old_file "${TEST_DIR}/OldListing_${old_mode}.cmake")
    set(pattern_args "")

    if(old_mode STREQUAL "CASE")
        set(pattern_args
            -D "TEST_TAG_PATTERNS=${TEST_DIR}/TaggedByCase_tag_patterns.cmake")
    endif()

    execute_process(
        COMMAND "${CMAKE_COMMAND}"
            -D "TEST_EXECUTABLE=${OLD_LISTING}"
            -D "TEST_TARGET=OldListing"
            -D "TEST_PREFIX=Old:"
            -D "TEST_GROUP_BY=${old_mode}"
            -D "CTEST_FILE=${old_file}"
            ${pattern_args}
            -P "${ADD_TESTS_SCRIPT}"
        OUTPUT_VARIABLE discovery_output
        ERROR_VARIABLE discovery_output
        RESULT_VARIABLE result
    )

    if(NOT result EQUAL 0)
        report("${old_mode} discovery of OldListing failed: ${discovery_output}")
        continue()
    endif()

    file(READ "${old_file}" old_text)
    file(READ "${TEST_DIR}/OldListing_${old_mode}_labels.cmake" old_labels)

    if(old_mode STREQUAL "CASE")
        set(expected_texts
            "add_test(\"Old:Old/one\" \"${OLD_LISTING}\" \"--test\" \"Old/one\")"
            "add_test(\"Old:Spaced old name\" \"${OLD_LISTING}\" \"--test\" \"Spaced old name\")")
        string(CONCAT expected_labels
            "set(nano_labels \${OldListing_PROPERTY_LABELS} [==[nightly]==])\n"
            "list(REMOVE_DUPLICATES nano_labels)\n"
            "set_tests_properties([==[Old:Old/Huge]==] PROPERTIES LABELS \"\${nano_labels}\")\n"
            "set(nano_labels \${OldListing_PROPERTY_LABELS} [==[spaced]==])\n"
            "list(REMOVE_DUPLICATES nano_labels)\n"
            "set_tests_properties([==[Old:Spaced old name]==] PROPERTIES LABELS \"\${nano_labels}\")\n")
    else()
        set(expected_texts
            "add_test(\"Old:Old\" \"${OLD_LISTING}\" \"--test-group\" \"Old\")"
            "add_test(\"Old:Spaced old name\" \"${OLD_LISTING}\" \"--test-group\" \"Spaced old name\")")
        set(expected_labels "")
    endif()

    foreach(expected_text IN LISTS expected_texts)
        string(FIND "${old_text}" "${expected_text}" position)

        if(position EQUAL -1)
            report("${old_mode} OldListing entries lack '${expected_text}':\n${old_text}")
        endif()
    endforeach()

    if(NOT old_labels STREQUAL expected_labels)
        report("${old_mode} OldListing labels are:\n${old_labels}")
    endif()
endforeach()

# Discovery itself, rerun for each mode: no warning, and the same entries and
# labels the POST_BUILD step wrote. Untagged executables have no labels.
foreach(mode_target IN ITEMS
        "CASE|Case:|GroupedByCase|${GROUPED_BY_CASE}"
        "PREFIX|Prefix:|GroupedByPrefix|${GROUPED_BY_PREFIX}"
        "EXECUTABLE|Whole:|GroupedWhole|${GROUPED_WHOLE}"
        "CASE|TagCase:|TaggedByCase|${TAGGED_BY_CASE}"
        "PREFIX|TagPrefix:|TaggedByPrefix|${TAGGED_BY_PREFIX}"
        "EXECUTABLE|TagWhole:|TaggedWhole|${TAGGED_WHOLE}"
        "EXECUTABLE|NightlyWhole:|NightlyWhole|${NIGHTLY_WHOLE}")
    string(REPLACE "|" ";" mode_target "${mode_target}")
    list(GET mode_target 0 mode)
    list(GET mode_target 1 prefix)
    list(GET mode_target 2 target)
    list(GET mode_target 3 executable)

    set(rediscovered "${TEST_DIR}/${target}_rediscovered.cmake")
    set(patterns_file "${TEST_DIR}/${target}_tag_patterns.cmake")
    set(pattern_args "")

    if(EXISTS "${patterns_file}")
        set(pattern_args -D "TEST_TAG_PATTERNS=${patterns_file}")
    endif()

    execute_process(
        COMMAND "${CMAKE_COMMAND}"
            -D "TEST_EXECUTABLE=${executable}"
            -D "TEST_TARGET=${target}"
            -D "TEST_PREFIX=${prefix}"
            -D "TEST_GROUP_BY=${mode}"
            -D "CTEST_FILE=${rediscovered}"
            ${pattern_args}
            -P "${ADD_TESTS_SCRIPT}"
        OUTPUT_VARIABLE discovery_output
        ERROR_VARIABLE discovery_output
        RESULT_VARIABLE result
    )

    if(NOT result EQUAL 0)
        report("${mode} discovery failed: ${discovery_output}")
    endif()

    string(FIND "${discovery_output}" "Warning" position)

    if(NOT position EQUAL -1)
        report("${mode} discovery warned: ${discovery_output}")
    endif()

    file(READ "${rediscovered}" rediscovered_text)
    file(READ "${TEST_DIR}/${target}_tests.cmake" registered_text)

    if(NOT rediscovered_text STREQUAL registered_text)
        report("${mode} discovery wrote:\n${rediscovered_text}")
    endif()

    file(READ "${TEST_DIR}/${target}_rediscovered_labels.cmake" rediscovered_labels)
    file(READ "${TEST_DIR}/${target}_tests_labels.cmake" registered_labels)

    if(NOT rediscovered_labels STREQUAL registered_labels)
        report("${mode} discovery wrote labels:\n${rediscovered_labels}")
    endif()

    if(target MATCHES "^Grouped" AND NOT registered_labels STREQUAL "")
        report("untagged ${target} has labels:\n${registered_labels}")
    endif()
endforeach()

# A target that was never built fails the CTest run and is named in its output.
# Run from a directory of its own, without the target's WILL_FAIL property.
set(not_built_dir "${TEST_DIR}/NotBuiltCheck")
file(WRITE "${not_built_dir}/CTestTestfile.cmake"
    "include([==[${TEST_DIR}/NeverBuilt_tests.cmake]==])\n")

execute_process(
    COMMAND "${CTEST_COMMAND}" --test-dir "${not_built_dir}" --output-on-failure
    OUTPUT_VARIABLE not_built_output
    ERROR_VARIABLE not_built_output
    RESULT_VARIABLE result
)

if(result EQUAL 0)
    report("ctest passed for a target that was not built")
endif()

string(FIND "${not_built_output}" "NeverBuilt has not been built" position)

if(position EQUAL -1)
    report("ctest did not say NeverBuilt was not built:\n${not_built_output}")
endif()

# A grouped run with a failing case runs the rest and names the failure.
execute_process(
    COMMAND "${FAILING_GROUP}" --test-group Failing
    OUTPUT_VARIABLE output
    RESULT_VARIABLE result
)

if(result EQUAL 0)
    report("a group with a failing case exited 0")
endif()

foreach(expected_text
        "PASS  Failing/passesBefore"
        "FAIL  Failing/failsOnPurpose"
        "PASS  Failing/passesAfter"
        "2 passed, 1 failed, 3 total"
        "Failed tests:\n  Failing/failsOnPurpose\n")
    string(FIND "${output}" "${expected_text}" position)

    if(position EQUAL -1)
        report("the grouped output lacks '${expected_text}'")
    endif()
endforeach()

string(FIND "${output}" "Other/" position)

if(NOT position EQUAL -1)
    report("the group ran a case outside it")
endif()

if(errors)
    message(FATAL_ERROR "Discovery checks failed:${errors}\n\nOutput:\n${output}")
endif()

message(STATUS "All discovery checks passed")
