#pragma once

#include "TestBody.h"

#include <source_location>
#include <string_view>

namespace nano
{

struct RunOptions
{
    std::string_view test;
    bool listTests = false;

    // Runs the case named exactly 'group' and every case under 'group/'.
    std::string_view group;
};

//'TestProxy' is a dummy value that needs to be returns from 'test'.
struct TestProxy
{
    TestProxy& operator=(TestBody body);

    std::string_view name;
};

// Register a test with a body directly.
bool test(std::string_view name, TestBody body);

// Return a proxy for the operator= syntax.
TestProxy test(std::string_view name);

// Run all registered tests. Returns 0 on success, 1 on failure.
// Supports --list-tests, --test <name> and --test-group <name> when argc/argv
// are provided.
int run(int argc = 0, char* argv[] = nullptr);

// Same as the argc/argv version but supports manual argument passing:
int run(const RunOptions& options = {});

// Assert that expr is true.
void check(bool expr, std::source_location loc = std::source_location::current());

// Same, with a description of the expression for the failure report.
void check(bool expr,
           std::string_view exprStr,
           std::source_location loc = std::source_location::current());

} // namespace nano
