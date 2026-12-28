# Reads 'TAG <label> MATCHING <regex>' and 'NIGHTLY_MATCHING <regex>' from
# the arguments of the calling function 'caller', which has 'count' of them,
# into out_var as alternating labels and regexes, with any ';' in a regex
# swapped for the ASCII 26 character (_nano_write_tag_patterns swaps it
# back). A macro, so that it reads the caller's ARGV<n> variables, which keep
# a ';' inside one argument.
macro(_nano_read_tag_patterns caller count out_var)
    set(${out_var} "")
    string(ASCII 26 _nano_semicolon)
    set(_nano_index 1)

    while(_nano_index LESS ${count})
        set(_nano_word "${ARGV${_nano_index}}")
        math(EXPR _nano_next "${_nano_index} + 1")

        if(_nano_word STREQUAL "TAG")
            math(EXPR _nano_keyword "${_nano_index} + 2")
            math(EXPR _nano_regex "${_nano_index} + 3")

            if(NOT _nano_regex LESS ${count}
                OR NOT "${ARGV${_nano_keyword}}" STREQUAL "MATCHING")
                message(FATAL_ERROR
                    "${caller}: TAG takes the form 'TAG <label> MATCHING <regex>'")
            endif()

            set(_nano_label "${ARGV${_nano_next}}")
            string(REPLACE ";" "${_nano_semicolon}" _nano_pattern
                "${ARGV${_nano_regex}}")
            math(EXPR _nano_index "${_nano_index} + 4")
        elseif(_nano_word STREQUAL "NIGHTLY_MATCHING")
            if(NOT _nano_next LESS ${count})
                message(FATAL_ERROR
                    "${caller}: NIGHTLY_MATCHING takes a regex")
            endif()

            set(_nano_label nightly)
            string(REPLACE ";" "${_nano_semicolon}" _nano_pattern
                "${ARGV${_nano_next}}")
            math(EXPR _nano_index "${_nano_index} + 2")
        else()
            math(EXPR _nano_index "${_nano_index} + 1")
            continue()
        endif()

        if(_nano_label STREQUAL "" OR _nano_label MATCHES ";")
            message(FATAL_ERROR
                "${caller}: a TAG label must be non-empty, without ';'")
        endif()

        if(_nano_pattern STREQUAL "")
            message(FATAL_ERROR "${caller}: a MATCHING regex must not be empty")
        endif()

        list(APPEND ${out_var} "${_nano_label}" "${_nano_pattern}")
    endwhile()
endmacro()

# Turns the pairs from _nano_read_tag_patterns back into the arguments that
# produced them, for passing on to the next function.
function(_nano_tag_pattern_args patterns out_var)
    set(args "")

    while(patterns)
        list(POP_FRONT patterns label regex)
        list(APPEND args TAG "${label}" MATCHING "${regex}")
    endwhile()

    set(${out_var} "${args}" PARENT_SCOPE)
endfunction()

# Sets out_var to 'text' as a bracket argument long enough to hold it.
function(_nano_bracket text out_var)
    set(equals "==")

    while("${text}]" MATCHES "]${equals}]")
        string(APPEND equals "=")
    endwhile()

    set(${out_var} "[${equals}[${text}]${equals}]" PARENT_SCOPE)
endfunction()

# Writes the pairs from _nano_read_tag_patterns to 'file' as the script
# NanoTestAddTests.cmake includes, and sets hash_var to a hash of it. An
# invalid regex fails here, at configure time.
function(_nano_write_tag_patterns caller patterns file hash_var)
    string(ASCII 26 semicolon)
    set(content "")
    set(count 0)

    while(patterns)
        list(POP_FRONT patterns label regex)
        string(REPLACE "${semicolon}" ";" regex "${regex}")

        # Compiles the regex, so a bad one stops the configure.
        if("" MATCHES "${regex}")
        endif()

        _nano_bracket("${label}" label_arg)
        _nano_bracket("${regex}" regex_arg)
        string(APPEND content
            "set(tag_label_${count} ${label_arg})\n"
            "set(tag_regex_${count} ${regex_arg})\n")
        math(EXPR count "${count} + 1")
    endwhile()

    string(APPEND content "set(tag_pattern_count ${count})\n")
    file(WRITE "${file}" "${content}")
    string(MD5 hash "${content}")
    set(${hash_var} "${hash}" PARENT_SCOPE)
endfunction()

# nano_setup_target(TARGET [SOURCES ...] [TARGETS ...] [TEST_PREFIX prefix]
#                   [GROUP_BY CASE|PREFIX|EXECUTABLE]
#                   [TAG label MATCHING regex ...] [NIGHTLY_MATCHING regex ...]
#                   [PROPERTIES name value ...] [WITH_MAIN])
#
# Sets up an existing executable target for use with NanoTest:
# links NanoTest, optionally adds sources, links additional targets,
# and discovers tests. Pass WITH_MAIN to link NanoTestMain (a prebuilt
# main() that calls nano::run). The discovery options are those of
# nano_discover_tests.
#
# Usage:
#   nano_setup_target(MyTests SOURCES tests.cpp TARGETS MyLib)
#   nano_setup_target(MyTests SOURCES tests.cpp WITH_MAIN)

function(nano_setup_target TARGET)
    cmake_parse_arguments(PARSE_ARGV 1 ARG
        "WITH_MAIN" "TEST_PREFIX;GROUP_BY"
        "SOURCES;TARGETS;PROPERTIES;TAG;MATCHING;NIGHTLY_MATCHING")
    _nano_read_tag_patterns(nano_setup_target ${ARGC} _patterns)
    _nano_tag_pattern_args("${_patterns}" _tag_args)

    if(ARG_SOURCES)
        target_sources(${TARGET} PRIVATE ${ARG_SOURCES})
    endif()

    if(ARG_WITH_MAIN)
        target_link_libraries(${TARGET} PRIVATE NanoTestMain)
    else()
        target_link_libraries(${TARGET} PRIVATE NanoTest)
    endif()

    if(ARG_TARGETS)
        target_link_libraries(${TARGET} PRIVATE ${ARG_TARGETS})
    endif()

    nano_discover_tests(${TARGET}
        TEST_PREFIX "${ARG_TEST_PREFIX}"
        GROUP_BY "${ARG_GROUP_BY}"
        ${_tag_args}
        PROPERTIES ${ARG_PROPERTIES})
endfunction()

# nano_add_executable(TARGET [SOURCES ...] [TARGETS ...] [TEST_PREFIX prefix]
#                     [GROUP_BY CASE|PREFIX|EXECUTABLE]
#                     [TAG label MATCHING regex ...] [NIGHTLY_MATCHING regex ...]
#                     [PROPERTIES name value ...] [NO_MAIN])
#
# Creates a test executable, links NanoTestMain, and discovers individual
# tests. Pass NO_MAIN to link NanoTest instead (you provide your own main).
# The discovery options are those of nano_discover_tests.
#
# Usage:
#   nano_add_executable(MyTests SOURCES tests.cpp)
#   nano_add_executable(MyTests SOURCES tests.cpp NO_MAIN TARGETS MyLib)

function(nano_add_executable TARGET)
    cmake_parse_arguments(PARSE_ARGV 1 ARG
        "NO_MAIN" "TEST_PREFIX;GROUP_BY"
        "SOURCES;TARGETS;PROPERTIES;TAG;MATCHING;NIGHTLY_MATCHING")
    _nano_read_tag_patterns(nano_add_executable ${ARGC} _patterns)
    _nano_tag_pattern_args("${_patterns}" _tag_args)

    add_executable(${TARGET})

    set(_args SOURCES ${ARG_SOURCES})
    if(ARG_TARGETS)
        list(APPEND _args TARGETS ${ARG_TARGETS})
    endif()
    if(NOT ARG_NO_MAIN)
        list(APPEND _args WITH_MAIN)
    endif()

    nano_setup_target(${TARGET} ${_args}
        TEST_PREFIX "${ARG_TEST_PREFIX}"
        GROUP_BY "${ARG_GROUP_BY}"
        ${_tag_args}
        PROPERTIES ${ARG_PROPERTIES})
endfunction()

# nano_discover_tests(TARGET [TEST_PREFIX prefix]
#                     [GROUP_BY CASE|PREFIX|EXECUTABLE]
#                     [TAG label MATCHING regex ...] [NIGHTLY_MATCHING regex ...]
#                     [PROPERTIES name value ...])
#
# Discovers the test cases registered in a NanoTest executable and adds
# them to CTest after every build. GROUP_BY decides how many processes a
# run takes:
#
#   CASE        one CTest entry per case, running '--test <name>' (default).
#   PREFIX      one entry per first '/'-separated segment of the case names,
#               named after it and running '--test-group <segment>', which
#               runs the case named exactly that and every case under it:
#               'Net', 'Net/get' and 'Net/Socket/open' are the one entry 'Net'.
#   EXECUTABLE  one entry for the whole executable, named after the target.
#
# Entry names are TEST_PREFIX followed by the case, the group or the target
# name. When GROUP_BY is not given, the NANO_TEST_GROUP_BY variable is used,
# so a project can switch all of its executables at once.
#
# PROPERTIES are applied to every entry this call creates, through
# set_tests_properties; list values are passed whole. The entry names are
# also in the CTest-time variable <TARGET>_TESTS, for include files of your
# own appended to TEST_INCLUDE_FILES after this call.
#
# Labels: each case's C++ tags (nano::Tags) become CTest LABELS, so CI can
# run 'ctest -LE nightly' on pull requests and plain 'ctest' nightly.
# 'TAG <label> MATCHING <regex>', repeatable, adds <label> to every case whose
# name (without TEST_PREFIX) matches <regex>; 'NIGHTLY_MATCHING <regex>' is
# 'TAG nightly MATCHING <regex>'. Labels from tags and patterns are merged,
# without duplicates, and so are LABELS given in PROPERTIES. A PREFIX group or
# an EXECUTABLE entry whose cases don't all carry the same labels is
# registered case by case instead, as CASE would, so that every entry carries
# exactly the labels of what it runs. Entries without labels get no LABELS.

function(nano_discover_tests TARGET)
    cmake_parse_arguments(PARSE_ARGV 1 ARG
        "" "TEST_PREFIX;GROUP_BY" "PROPERTIES;TAG;MATCHING;NIGHTLY_MATCHING")
    _nano_read_tag_patterns(nano_discover_tests ${ARGC} _patterns)

    if(NOT ARG_GROUP_BY)
        set(ARG_GROUP_BY "${NANO_TEST_GROUP_BY}")
    endif()

    if(NOT ARG_GROUP_BY)
        set(ARG_GROUP_BY CASE)
    endif()

    if(NOT ARG_GROUP_BY MATCHES "^(CASE|PREFIX|EXECUTABLE)$")
        message(FATAL_ERROR
            "nano_discover_tests: GROUP_BY must be CASE, PREFIX or EXECUTABLE, "
            "not '${ARG_GROUP_BY}'")
    endif()

    if(CMAKE_CROSSCOMPILING)
        # Can't run the executable on the host when cross-compiling.
        # Fall back to registering the target as a single CTest entry.
        add_test(NAME ${TARGET} COMMAND ${TARGET})
        return()
    endif()

    set(_ctest_file "${CMAKE_CURRENT_BINARY_DIR}/${TARGET}_tests.cmake")

    # Placeholder so IDEs (notably CLion) see the test target at configure
    # time, before the first build. POST_BUILD replaces it with the real
    # entries. Until then it fails, so that a broken build can't look green.
    # The EXISTS guard prevents a reconfigure from clobbering
    # the real entries when the target is already up-to-date and POST_BUILD
    # won't re-run. The grouping options are on the POST_BUILD command line,
    # so changing them relinks the target and discovery runs again.
    if(NOT EXISTS "${_ctest_file}")
        set(_not_built_script
            "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/NanoTestNotBuilt.cmake")
        file(WRITE "${_ctest_file}"
            "add_test(${TARGET} \"${CMAKE_COMMAND}\""
            " -D \"TEST_TARGET=${TARGET}\" -P \"${_not_built_script}\")\n"
            "set([==[${TARGET}_TESTS]==] [==[${TARGET}]==])\n")
    endif()

    # Written by discovery next to the CTest file, with the entries' labels.
    set(_labels_file "${CMAKE_CURRENT_BINARY_DIR}/${TARGET}_tests_labels.cmake")

    if(NOT EXISTS "${_labels_file}")
        file(WRITE "${_labels_file}" "")
    endif()

    # The tag patterns go to a file rather than the command line, so that no
    # regex needs shell quoting; the hash of that file is on the command line
    # instead, so changing a pattern reruns discovery as GROUP_BY does.
    # Without patterns the command line is the same as before they existed.
    set(_pattern_args "")

    if(_patterns)
        set(_patterns_file
            "${CMAKE_CURRENT_BINARY_DIR}/${TARGET}_tag_patterns.cmake")
        _nano_write_tag_patterns(nano_discover_tests "${_patterns}"
            "${_patterns_file}" _patterns_hash)
        set(_pattern_args
            -D "TEST_TAG_PATTERNS=${_patterns_file}"
            -D "TEST_TAG_PATTERNS_HASH=${_patterns_hash}")
    endif()

    add_custom_command(
        TARGET ${TARGET} POST_BUILD
        COMMAND ${CMAKE_COMMAND}
            -D "TEST_EXECUTABLE=$<TARGET_FILE:${TARGET}>"
            -D "TEST_TARGET=${TARGET}"
            -D "TEST_PREFIX=${ARG_TEST_PREFIX}"
            -D "TEST_GROUP_BY=${ARG_GROUP_BY}"
            -D "CTEST_FILE=${_ctest_file}"
            ${_pattern_args}
            -P "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/NanoTestAddTests.cmake"
        VERBATIM
    )

    # Include the generated CTest file at test time.
    set_property(
        DIRECTORY APPEND PROPERTY
        TEST_INCLUDE_FILES "${_ctest_file}"
    )

    if(ARG_PROPERTIES)
        set(_properties_file
            "${CMAKE_CURRENT_BINARY_DIR}/${TARGET}_test_properties.cmake")

        set(_property_args "")
        set(_property_labels "")
        set(_is_name TRUE)
        set(_is_labels FALSE)
        foreach(_property IN LISTS ARG_PROPERTIES)
            string(APPEND _property_args " [==[${_property}]==]")

            # The LABELS value, kept for the labels file to merge with.
            if(_is_labels)
                set(_property_labels
                    "set([==[${TARGET}_PROPERTY_LABELS]==] [==[${_property}]==])\n")
            endif()

            if(_is_name AND _property STREQUAL "LABELS")
                set(_is_labels TRUE)
            else()
                set(_is_labels FALSE)
            endif()

            if(_is_name)
                set(_is_name FALSE)
            else()
                set(_is_name TRUE)
            endif()
        endforeach()

        file(WRITE "${_properties_file}"
            "if(${TARGET}_TESTS)\n"
            "    set_tests_properties(\${${TARGET}_TESTS} PROPERTIES"
            "${_property_args})\n"
            "endif()\n"
            "${_property_labels}")

        set_property(
            DIRECTORY APPEND PROPERTY
            TEST_INCLUDE_FILES "${_properties_file}"
        )
    endif()

    # After the PROPERTIES file: sets the labels of the entries that have
    # some, merged with the LABELS given in PROPERTIES.
    set_property(
        DIRECTORY APPEND PROPERTY
        TEST_INCLUDE_FILES "${_labels_file}"
    )
endfunction()
