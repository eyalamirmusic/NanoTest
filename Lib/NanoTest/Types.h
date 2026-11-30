#pragma once

#include "TestBody.h"

#include <string>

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
};

} // namespace nano
