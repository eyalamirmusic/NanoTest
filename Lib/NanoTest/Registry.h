#pragma once

#include "NanoTest.h"
#include "Printer.h"
#include "Types.h"

#include <exception>
#include <source_location>
#include <string_view>
#include <utility>
#include <vector>

namespace nano
{
constexpr bool areExceptionsEnabled()
{
#if __cpp_exceptions
    return true;
#else
    return false;
#endif
}

struct Registry
{
    void add(std::string_view nameToUse, TestBody bodyToUse)
    {
        add(nameToUse, Tags(), std::move(bodyToUse));
    }

    void add(std::string_view nameToUse, const Tags& tagsToUse, TestBody bodyToUse)
    {
        auto ownedTags = std::vector<std::string>();

        for (auto tag: tagsToUse)
            ownedTags.emplace_back(tag);

        tests.push_back(
            {std::string(nameToUse), std::move(bodyToUse), std::move(ownedTags)});
    }

    void fail(const std::source_location& loc,
              std::string_view expression,
              std::string_view message = {})
    {
        currentFailed = true;
        currentFailures.push_back({loc.file_name(),
                                   static_cast<int>(loc.line()),
                                   std::string(expression),
                                   std::string(message)});
    }

    // One name per line; withTags appends a tab and the tags joined by ';'
    // (nothing after the tab when the test has no tags).
    void listTests(bool withTags = false)
    {
        for (auto& test: tests)
        {
            std::cout << test.name;

            if (withTags)
            {
                std::cout << '\t';

                for (auto i = std::size_t(0); i < test.tags.size(); ++i)
                    std::cout << (i > 0 ? ";" : "") << test.tags[i];
            }

            std::cout << '\n';
        }
    }

    int run(const RunOptions& options = {})
    {
        auto filtered = filteredTests(options);

        Printer::header(filtered.size());

        auto passed = 0;
        auto failedNames = std::vector<std::string_view>();

        for (auto* test: filtered)
        {
            executeTest(*test);

            if (currentFailed)
            {
                failedNames.push_back(test->name);
                Printer::failure(test->name, currentFailures);
            }
            else
            {
                ++passed;
                Printer::pass(test->name);
            }
        }

        Printer::summary(passed, failedNames);
        return failedNames.empty() ? 0 : 1;
    }

    static bool isInGroup(std::string_view name, std::string_view group)
    {
        if (group.ends_with('/'))
            group.remove_suffix(1);

        if (!name.starts_with(group))
            return false;

        return name.size() == group.size() || name[group.size()] == '/';
    }

    static bool hasTag(const TestCase& test, std::string_view tag)
    {
        for (auto& t: test.tags)
        {
            if (t == tag)
                return true;
        }

        return false;
    }

private:
    static bool isSelected(const TestCase& test, const RunOptions& options)
    {
        if (!options.tag.empty() && !hasTag(test, options.tag))
            return false;

        if (!options.excludeTag.empty() && hasTag(test, options.excludeTag))
            return false;

        return isSelectedByName(test, options);
    }

    static bool isSelectedByName(const TestCase& test, const RunOptions& options)
    {
        if (options.test.empty() && options.group.empty())
            return true;

        if (!options.test.empty() && test.name == options.test)
            return true;

        return !options.group.empty() && isInGroup(test.name, options.group);
    }

    std::vector<TestCase*> filteredTests(const RunOptions& options)
    {
        auto result = std::vector<TestCase*>();

        for (auto& t: tests)
        {
            if (isSelected(t, options))
                result.push_back(&t);
        }

        return result;
    }

    void executeTest(TestCase& test)
    {
        currentFailed = false;
        currentFailures.clear();

#if __cpp_exceptions
        try
        {
            test.body();
        }
        catch (const std::exception& e)
        {
            recordException(e.what());
        }
        catch (...)
        {
            recordException("unknown exception");
        }
#else
        test.body();
#endif
    }

    void recordException(std::string_view what)
    {
        currentFailed = true;
        currentFailures.push_back({"<exception>", 0, "", std::string(what)});
    }

    std::vector<TestCase> tests;
    bool currentFailed = false;
    std::vector<TestFailure> currentFailures;
};

inline Registry& getRegistry()
{
    static auto reg = Registry();
    return reg;
}

// Unknown arguments are ignored.
inline RunOptions parseArguments(int argc, char* argv[])
{
    auto options = RunOptions();

    for (auto i = 1; i < argc; ++i)
    {
        auto arg = std::string_view(argv[i]);
        auto hasValue = i + 1 < argc;

        if (arg == "--list-tests")
            options.listTests = true;
        else if (arg == "--with-tags")
            options.withTags = true;
        else if (arg == "--test" && hasValue)
            options.test = argv[++i];
        else if (arg == "--test-group" && hasValue)
            options.group = argv[++i];
        else if (arg == "--tag" && hasValue)
            options.tag = argv[++i];
        else if (arg == "--exclude-tag" && hasValue)
            options.excludeTag = argv[++i];
    }

    return options;
}

} // namespace nano
