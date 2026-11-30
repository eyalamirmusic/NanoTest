#include "NanoTest.h"

#include "Registry.h"

#include <utility>

namespace nano
{

TestProxy& TestProxy::operator=(TestBody body)
{
    test(name, std::move(body));
    return *this;
}

bool test(std::string_view name, TestBody body)
{
    getRegistry().add(name, std::move(body));
    return true;
}

TestProxy test(std::string_view name)
{
    return {name};
}

int run(const RunOptions& options)
{
    auto& reg = getRegistry();

    if (options.listTests)
    {
        reg.listTests();
        return 0;
    }

    return reg.run(options);
}

int run(int argc, char* argv[])
{
    auto options = RunOptions();

    for (auto i = 1; i < argc; ++i)
    {
        auto arg = std::string_view(argv[i]);

        if (arg == "--list-tests")
            options.listTests = true;
        else if (arg == "--test" && i + 1 < argc)
            options.test = argv[++i];
        else if (arg == "--test-group" && i + 1 < argc)
            options.group = argv[++i];
    }

    return run(options);
}

void check(bool expr, std::source_location loc)
{
    if (!expr)
        getRegistry().fail(loc, {});
}

void check(bool expr, std::string_view exprStr, std::source_location loc)
{
    if (!expr)
        getRegistry().fail(loc, exprStr);
}

} // namespace nano
