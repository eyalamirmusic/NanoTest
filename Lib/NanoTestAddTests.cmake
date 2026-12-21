# Script invoked at build time by nano_discover_tests().
# Runs the test executable with --list-tests --with-tags and generates
# add_test() calls: one per case (CASE), one per first name segment (PREFIX)
# or one for the whole executable (EXECUTABLE).
#
# Each case's labels are its C++ tags plus the label of every TAG ... MATCHING
# pattern (read from TEST_TAG_PATTERNS) its name matches. A group whose cases
# don't all carry the same labels is registered case by case instead, as CASE
# would, so that every entry carries exactly the labels of the cases it runs.
# The labels go to a second file next to CTEST_FILE (X.cmake -> X_labels.cmake),
# which nano_discover_tests includes after the PROPERTIES file, so that they
# merge with any LABELS given there.

# A script run with cmake -P sets no policy version, so on CMake 3.x every
# list() over an empty element warns under CMP0007.
cmake_policy(VERSION 3.31)

execute_process(
    COMMAND "${TEST_EXECUTABLE}" --list-tests --with-tags
    OUTPUT_VARIABLE test_list
    RESULT_VARIABLE result
    OUTPUT_STRIP_TRAILING_WHITESPACE
)

if(NOT result EQUAL 0)
    message(FATAL_ERROR "Failed to list tests from ${TEST_EXECUTABLE}")
endif()

if(CTEST_FILE MATCHES "^(.*)\\.cmake$")
    set(labels_file "${CMAKE_MATCH_1}_labels.cmake")
else()
    set(labels_file "${CTEST_FILE}_labels.cmake")
endif()

set(tag_pattern_count 0)

if(TEST_TAG_PATTERNS)
    include("${TEST_TAG_PATTERNS}")
endif()

# Each line is "name<TAB>tag1;tag2". A ';' would split the list of lines, so
# it is swapped for a control character first and swapped back per field.
string(ASCII 26 semicolon)
string(REPLACE ";" "${semicolon}" test_list "${test_list}")
string(REPLACE "\n" ";" lines "${test_list}")

# Cases by index: case_name_<i> and case_labels_<i>, plus case_key_<i>, the
# sorted labels, for comparing the label sets of a group.
set(case_count 0)

foreach(line IN LISTS lines)
    # Tags never hold a tab, so the last one ends the name. A line without
    # one (an executable from before --with-tags) is an untagged case.
    string(FIND "${line}" "\t" tab REVERSE)

    if(tab EQUAL -1)
        set(test_name "${line}")
        set(labels "")
    else()
        string(SUBSTRING "${line}" 0 ${tab} test_name)
        math(EXPR tags_start "${tab} + 1")
        string(SUBSTRING "${line}" ${tags_start} -1 labels)
    endif()

    if(test_name STREQUAL "")
        continue()
    endif()

    string(REPLACE "${semicolon}" ";" test_name "${test_name}")
    string(REPLACE "${semicolon}" ";" labels "${labels}")

    if(tag_pattern_count GREATER 0)
        math(EXPR last_pattern "${tag_pattern_count} - 1")

        foreach(pattern RANGE ${last_pattern})
            if(test_name MATCHES "${tag_regex_${pattern}}")
                list(APPEND labels "${tag_label_${pattern}}")
            endif()
        endforeach()
    endif()

    list(REMOVE_ITEM labels "")
    list(REMOVE_DUPLICATES labels)
    set(key "${labels}")
    list(SORT key)

    set("case_name_${case_count}" "${test_name}")
    set("case_labels_${case_count}" "${labels}")
    set("case_key_${case_count}" "${key}")
    math(EXPR case_count "${case_count} + 1")
endforeach()

set(ctest_names "")
set(ctest_content "")
set(labels_content "")

# Adds one add_test() line to ctest_content and, if 'labels' is not empty,
# the lines setting them to labels_content; both are written to their files
# once at the end. A function rather than a macro, so that names containing
# '${', ';', quotes or backslashes reach the generated file unchanged.
function(nano_write_test ctest_name labels)
    set(line "add_test(\"${ctest_name}\" \"${TEST_EXECUTABLE}\"")

    foreach(arg IN LISTS ARGN)
        string(APPEND line " \"${arg}\"")
    endforeach()

    string(APPEND line ")\n")
    set(ctest_content "${ctest_content}${line}" PARENT_SCOPE)

    list(APPEND ctest_names "${ctest_name}")
    set(ctest_names "${ctest_names}" PARENT_SCOPE)

    if(labels)
        set(label_args "")

        foreach(label IN LISTS labels)
            string(APPEND label_args " [==[${label}]==]")
        endforeach()

        # <TARGET>_PROPERTY_LABELS holds the LABELS given in PROPERTIES.
        string(APPEND labels_content
            "set(nano_labels \${${TEST_TARGET}_PROPERTY_LABELS}${label_args})\n"
            "list(REMOVE_DUPLICATES nano_labels)\n"
            "set_tests_properties([==[${ctest_name}]==] PROPERTIES"
            " LABELS \"\${nano_labels}\")\n")
        set(labels_content "${labels_content}" PARENT_SCOPE)
    endif()
endfunction()

# The CASE entry of case 'index'.
function(nano_write_case index)
    nano_write_test("${TEST_PREFIX}${case_name_${index}}"
        "${case_labels_${index}}" --test "${case_name_${index}}")
    set(ctest_content "${ctest_content}" PARENT_SCOPE)
    set(ctest_names "${ctest_names}" PARENT_SCOPE)
    set(labels_content "${labels_content}" PARENT_SCOPE)
endfunction()

# Sets out_var to TRUE if the cases at 'indices' carry different labels.
function(nano_labels_differ indices out_var)
    list(GET indices 0 first)
    set(differ FALSE)

    foreach(index IN LISTS indices)
        if(NOT case_key_${index} STREQUAL case_key_${first})
            set(differ TRUE)
        endif()
    endforeach()

    set(${out_var} ${differ} PARENT_SCOPE)
endfunction()

if(case_count GREATER 0)
    math(EXPR last_case "${case_count} - 1")
    set(all_cases "")

    foreach(index RANGE ${last_case})
        list(APPEND all_cases ${index})
    endforeach()
else()
    set(all_cases "")
endif()

if(TEST_GROUP_BY STREQUAL "EXECUTABLE")
    if(all_cases)
        nano_labels_differ("${all_cases}" mixed)

        if(mixed)
            foreach(index IN LISTS all_cases)
                nano_write_case(${index})
            endforeach()
        else()
            nano_write_test("${TEST_PREFIX}${TEST_TARGET}" "${case_labels_0}")
        endif()
    endif()
elseif(TEST_GROUP_BY STREQUAL "PREFIX")
    # group_<g>_cases holds the indices of the cases in the g-th group.
    set(groups "")

    foreach(index IN LISTS all_cases)
        string(REGEX REPLACE "/.*" "" group "${case_name_${index}}")

        if(group STREQUAL "")
            set(group "${case_name_${index}}")
        endif()

        list(FIND groups "${group}" group_index)

        if(group_index EQUAL -1)
            list(LENGTH groups group_index)
            list(APPEND groups "${group}")
        endif()

        list(APPEND "group_${group_index}_cases" ${index})
    endforeach()

    set(group_index 0)

    foreach(group IN LISTS groups)
        set(group_cases "${group_${group_index}_cases}")
        nano_labels_differ("${group_cases}" mixed)

        if(mixed)
            foreach(index IN LISTS group_cases)
                nano_write_case(${index})
            endforeach()
        else()
            list(GET group_cases 0 first)
            nano_write_test("${TEST_PREFIX}${group}" "${case_labels_${first}}"
                --test-group "${group}")
        endif()

        math(EXPR group_index "${group_index} + 1")
    endforeach()
else()
    foreach(index IN LISTS all_cases)
        nano_write_case(${index})
    endforeach()
endif()

list(JOIN ctest_names "]==] [==[" ctest_name_args)

file(WRITE "${CTEST_FILE}" "${ctest_content}"
    "set([==[${TEST_TARGET}_TESTS]==] [==[${ctest_name_args}]==])\n")

file(WRITE "${labels_file}" "${labels_content}")
