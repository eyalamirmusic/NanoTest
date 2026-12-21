#include "NanoTest.h"

#include "Registry.h"

#include <utility>

namespace nano
{

TestProxy& TestProxy::operator=(TestBody body)
{
    test(name, tags, std::move(body));
    return *this;
}

bool test(std::string_view name, TestBody body)
{
    getRegistry().add(name, std::move(body));
    return true;
}

bool test(std::string_view name, Tags tags, TestBody body)
{
    getRegistry().add(name, tags, std::move(body));
    return true;
}

TestProxy test(std::string_view name)
{
    return {name};
}

TestProxy test(std::string_view name, Tags tags)
{
    return {name, tags};
}

int run(const RunOptions& options)
{
    auto& reg = getRegistry();

    if (options.listTests)
    {
        reg.listTests(options.withTags);
        return 0;
    }

    return reg.run(options);
}

int run(int argc, char* argv[])
{
    return run(parseArguments(argc, argv));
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
