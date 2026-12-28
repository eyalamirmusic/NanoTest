nano_add_executable(NanoTestFunctions
    SOURCES FunctionTestsWithMain.cpp)

add_executable(CustomMain FunctionTests.cpp)
nano_setup_target(CustomMain TEST_PREFIX "MainTests:")

add_subdirectory(DummyLibraryUnderTest)
nano_add_executable(LibTest.cpp SOURCES LibTest.cpp TARGETS DummyLibraryUnderTest)

nano_add_executable(NanoTestFilters SOURCES FilterTests.cpp GROUP_BY PREFIX)

nano_add_executable(NanoTestBodies SOURCES TestBodyTests.cpp NO_MAIN)

nano_add_executable(NanoTestTags SOURCES TagTests.cpp)

nano_add_executable(GroupedByCase
    SOURCES GroupedTests.cpp
    TEST_PREFIX "Case:")

nano_add_executable(GroupedByPrefix
    SOURCES GroupedTests.cpp
    TEST_PREFIX "Prefix:"
    GROUP_BY PREFIX
    PROPERTIES LABELS grouped RESOURCE_LOCK "lockA;lockB")

nano_add_executable(GroupedWhole
    SOURCES GroupedTests.cpp
    TEST_PREFIX "Whole:"
    GROUP_BY EXECUTABLE
    PROPERTIES LABELS whole)

# Labels from C++ tags and from patterns (the ';' in "^Spaced|;never" checks
# that a regex keeps it).
nano_add_executable(TaggedByCase
    SOURCES TaggedCases.cpp
    TEST_PREFIX "TagCase:"
    TAG nightly MATCHING "/Slow/|Huge"
    TAG gpu MATCHING "^Render/"
    TAG spaced MATCHING "^Spaced|;never")

nano_add_executable(TaggedByPrefix
    SOURCES TaggedCases.cpp
    TEST_PREFIX "TagPrefix:"
    GROUP_BY PREFIX
    NIGHTLY_MATCHING "/Slow/|Huge"
    TAG gpu MATCHING "^Render/"
    PROPERTIES LABELS "tagged;gpu" TIMEOUT 100)

nano_add_executable(TaggedWhole
    SOURCES TaggedCases.cpp
    TEST_PREFIX "TagWhole:"
    GROUP_BY EXECUTABLE
    NIGHTLY_MATCHING "/Slow/|Huge"
    TAG gpu MATCHING "^Render/")

add_executable(NightlyWhole GroupedTests.cpp)
nano_setup_target(NightlyWhole
    WITH_MAIN
    TEST_PREFIX "NightlyWhole:"
    GROUP_BY EXECUTABLE
    NIGHTLY_MATCHING ".")

if(NOT CMAKE_CROSSCOMPILING)
    add_executable(FailingGroup FailingGroup.cpp)
    target_link_libraries(FailingGroup PRIVATE NanoTestMain)

    add_executable(OldListing OldListing.cpp)

    # Left out of the build: its CTest entry has to fail.
    nano_add_executable(NeverBuilt
        SOURCES GroupedTests.cpp
        PROPERTIES WILL_FAIL TRUE)
    set_target_properties(NeverBuilt PROPERTIES EXCLUDE_FROM_ALL TRUE)

    add_test(NAME CheckDiscovery
        COMMAND ${CMAKE_COMMAND}
            -D "CTEST_COMMAND=${CMAKE_CTEST_COMMAND}"
            -D "TEST_DIR=${CMAKE_CURRENT_BINARY_DIR}"
            -D "FAILING_GROUP=$<TARGET_FILE:FailingGroup>"
            -D "ADD_TESTS_SCRIPT=${NanoTest_SOURCE_DIR}/Lib/NanoTestAddTests.cmake"
            -D "GROUPED_BY_CASE=$<TARGET_FILE:GroupedByCase>"
            -D "GROUPED_BY_PREFIX=$<TARGET_FILE:GroupedByPrefix>"
            -D "GROUPED_WHOLE=$<TARGET_FILE:GroupedWhole>"
            -D "TAGGED_BY_CASE=$<TARGET_FILE:TaggedByCase>"
            -D "TAGGED_BY_PREFIX=$<TARGET_FILE:TaggedByPrefix>"
            -D "TAGGED_WHOLE=$<TARGET_FILE:TaggedWhole>"
            -D "NIGHTLY_WHOLE=$<TARGET_FILE:NightlyWhole>"
            -D "OLD_LISTING=$<TARGET_FILE:OldListing>"
            -P "${CMAKE_CURRENT_SOURCE_DIR}/CheckDiscovery.cmake")
endif()
