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

    // Further narrows the selection above: only cases carrying 'tag', and
    // none carrying 'excludeTag'. Empty means no tag filter.
    std::string_view tag {};
    std::string_view excludeTag {};

    // With listTests: print "name<TAB>tag1;tag2" per case instead of "name".
    bool withTags = false;
};

template <typename T>
concept TagText = requires(void (*take)(std::string_view), const T& text) {
    take(text);
};

// Text tags attached to a test, e.g. nano::Tags::nightly().add("gpu").
// Holds views only: the tag text must outlive the call to 'test' (string
// literals always do); the registry copies it at registration.
// Up to maxTags tags are kept; add() ignores empty tags, duplicates and any
// tag past maxTags. Tags should not contain ';', tabs or newlines.
struct Tags
{
    static constexpr int maxTags = 8;
    static constexpr std::string_view nightlyName = "nightly";

    constexpr Tags() = default;

    template <TagText... Texts>
        requires(sizeof...(Texts) > 0 && sizeof...(Texts) <= maxTags)
    constexpr explicit Tags(const Texts&... tagsToAdd)
    {
        (add(tagsToAdd), ...);
    }

    // Tests meant for nightly (long) runs rather than every build.
    static constexpr Tags nightly() { return Tags(nightlyName); }

    constexpr Tags& add(std::string_view tag) &
    {
        if (!tag.empty() && !has(tag) && count < maxTags)
            texts[count++] = tag;

        return *this;
    }

    constexpr Tags add(std::string_view tag) &&
    {
        add(tag);
        return *this;
    }

    constexpr bool has(std::string_view tag) const
    {
        for (auto i = 0; i < count; ++i)
        {
            if (texts[i] == tag)
                return true;
        }

        return false;
    }

    constexpr int size() const { return count; }
    constexpr const std::string_view* begin() const { return texts; }
    constexpr const std::string_view* end() const { return texts + count; }

    std::string_view texts[maxTags] {};
    int count = 0;
};

//'TestProxy' is a dummy value that needs to be returns from 'test'.
struct TestProxy
{
    TestProxy& operator=(TestBody body);

    std::string_view name;
    Tags tags {};
};

// Register a test with a body directly.
bool test(std::string_view name, TestBody body);

// Same, with tags.
bool test(std::string_view name, Tags tags, TestBody body);

// Return a proxy for the operator= syntax.
TestProxy test(std::string_view name);

// Same, with tags.
TestProxy test(std::string_view name, Tags tags);

// Run all registered tests. Returns 0 on success, 1 on failure.
// Supports --list-tests [--with-tags], --test <name>, --test-group <name>,
// --tag <tag> and --exclude-tag <tag> when argc/argv are provided.
// --list-tests lists every registered test regardless of the filters.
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
