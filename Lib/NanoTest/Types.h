#pragma once

#include "TestBody.h"

#include <string>
#include <vector>

namespace nano
{

struct TestFailure
{
    std::string file;
    int line;
    std::string expression;
    std::string message;
};

struct TestCase
{
    std::string name;
    TestBody body;
    std::vector<std::string> tags {};
};

} // namespace nano
