# Run by CTest in place of a test executable's entries until its first build,
# which replaces them with the real ones. Always fails.

message(FATAL_ERROR
    "${TEST_TARGET} has not been built.\n"
    "Build it to discover and run its tests.")
