#include <NanoTest/NanoTest.h>
#include <NanoTest/Registry.h>

#include <iostream>
#include <sstream>
#include <string>
#include <string_view>
#include <vector>

using namespace nano;

namespace
{
using Names = std::vector<std::string>;

// An untagged test still resolves to the TestBody overloads, not to Tags.
template <typename F>
concept ConvertsToTags = requires(F f) { Tags(f); };

template <typename F>
concept RegistersDirectly = requires(F f, void (*expectBool)(bool)) {
    expectBool(test("x", f));
    expectBool(test("x", Tags::nightly(), f));
};

template <typename F>
concept RegistersThroughProxy = requires(F f) {
    test("x") = f;
    test("x", Tags::nightly()) = f;
};

using EmptyLambda = decltype([] {});
static_assert(!ConvertsToTags<EmptyLambda>);
static_assert(ConvertsToTags<const char*>);
static_assert(RegistersDirectly<EmptyLambda>);
static_assert(RegistersThroughProxy<EmptyLambda>);

static_assert(Tags::nightly().size() == 1);
static_assert(*Tags::nightly().begin() == "nightly");
static_assert(Tags::nightlyName == "nightly");

struct CoutCapture
{
    CoutCapture() : previous(std::cout.rdbuf(stream.rdbuf())) {}
    ~CoutCapture() { std::cout.rdbuf(previous); }

    std::string text() const { return stream.str(); }

    std::ostringstream stream;
    std::streambuf* previous;
};

Names toNames(const Tags& tags)
{
    auto result = Names();

    for (auto tag: tags)
        result.emplace_back(tag);

    return result;
}

struct TaggedRegistry
{
    TaggedRegistry()
    {
        addCase("Plain", Tags());
        addCase("Net/download", Tags::nightly());
        addCase("Render/huge", Tags::nightly().add("gpu"));
        addCase("Render/shader", Tags {"gpu", "slow"});
    }

    void addCase(const std::string& name, const Tags& tags)
    {
        registry.add(name, tags, [this, name] { ran.push_back(name); });
    }

    Names runWith(const RunOptions& options)
    {
        ran.clear();
        exitCode = registry.run(options);
        return ran;
    }

    std::string list(bool withTags)
    {
        auto capture = CoutCapture();
        registry.listTests(withTags);
        return capture.text();
    }

    Registry registry;
    Names ran;
    int exitCode = -1;
};

std::string globalListing(bool withTags)
{
    auto capture = CoutCapture();
    getRegistry().listTests(withTags);
    return capture.text();
}
} // namespace

auto taggedWithBody = test("Tags/registeredWithBody", Tags::nightly(), [] {});

auto taggedWithProxy = test("Tags/registeredWithProxy", Tags::nightly().add("gpu")) =
    [] {};

auto constructionKeepsOrder = test("Tags/constructionKeepsOrder") = []
{
    check(Tags().size() == 0);
    check(toNames(Tags {"gpu", "slow"}) == Names {"gpu", "slow"});
    check(toNames(Tags {std::string_view("a")}) == Names {"a"});
};

auto nightlyIsATextTag = test("Tags/nightlyIsATextTag") = []
{
    check(toNames(Tags::nightly()) == Names {"nightly"});
    check(Tags::nightly().has("nightly"));
    check(Tags {"nightly"}.has(Tags::nightlyName));
};

auto addChains = test("Tags/addChains") = []
{
    check(toNames(Tags::nightly().add("gpu").add("slow"))
          == Names {"nightly", "gpu", "slow"});

    auto tags = Tags();
    tags.add("a").add("b");
    check(toNames(tags) == Names {"a", "b"});
};

auto addIgnoresEmptyDuplicatesAndOverflow =
    test("Tags/addIgnoresEmptyDuplicatesAndOverflow") = []
{
    check(toNames(Tags::nightly().add("nightly").add("")) == Names {"nightly"});

    auto tags = Tags();
    auto texts = Names {"0", "1", "2", "3", "4", "5", "6", "7", "8", "9"};

    for (auto& text: texts)
        tags.add(text);

    check(tags.size() == Tags::maxTags);
    check(toNames(tags) == Names(texts.begin(), texts.begin() + Tags::maxTags));
};

auto tagSelectsTaggedCases = test("Tags/tagSelectsTaggedCases") = []
{
    auto recorder = TaggedRegistry();
    check(recorder.runWith({.tag = "nightly"})
          == Names {"Net/download", "Render/huge"});
    check(recorder.runWith({.tag = "gpu"}) == Names {"Render/huge", "Render/shader"});
    check(recorder.runWith({.tag = "missing"}).empty());
    check(recorder.exitCode == 0);
};

auto excludeTagSkipsTaggedCases = test("Tags/excludeTagSkipsTaggedCases") = []
{
    auto recorder = TaggedRegistry();
    check(recorder.runWith({.excludeTag = "nightly"})
          == Names {"Plain", "Render/shader"});
    check(recorder.runWith({.tag = "gpu", .excludeTag = "nightly"})
          == Names {"Render/shader"});
};

auto tagFiltersCombineWithNames = test("Tags/tagFiltersCombineWithNames") = []
{
    auto recorder = TaggedRegistry();
    check(recorder.runWith({.group = "Render", .tag = "nightly"})
          == Names {"Render/huge"});
    check(recorder.runWith({.test = "Plain", .tag = "nightly"}).empty());
    check(recorder.runWith({.group = "Render", .excludeTag = "slow"})
          == Names {"Render/huge"});
};

auto listingWithTags = test("Tags/listingWithTags") = []
{
    auto recorder = TaggedRegistry();
    check(recorder.list(false)
          == "Plain\nNet/download\nRender/huge\nRender/shader\n");
    check(recorder.list(true)
          == "Plain\t\nNet/download\tnightly\nRender/huge\tnightly;gpu\n"
             "Render/shader\tgpu;slow\n");
};

auto globalRegistrationKeepsTags = test("Tags/globalRegistrationKeepsTags") = []
{
    auto listing = globalListing(true);
    check(listing.find("Tags/registeredWithBody\tnightly\n") != std::string::npos);
    check(listing.find("Tags/registeredWithProxy\tnightly;gpu\n")
          != std::string::npos);
    check(listing.find("Tags/addChains\t\n") != std::string::npos);

    auto plain = globalListing(false);
    check(plain.find("Tags/registeredWithBody\n") != std::string::npos);
    check(plain.find('\t') == std::string::npos);
};

auto argumentsParseTagFlags = test("Tags/argumentsParseTagFlags") = []
{
    char program[] = "tests";
    char listFlag[] = "--list-tests";
    char withTagsFlag[] = "--with-tags";
    char tagFlag[] = "--tag";
    char tagValue[] = "nightly";
    char excludeFlag[] = "--exclude-tag";
    char excludeValue[] = "gpu";
    char groupFlag[] = "--test-group";
    char groupValue[] = "Net";

    char* argv[] = {program,
                    listFlag,
                    withTagsFlag,
                    tagFlag,
                    tagValue,
                    excludeFlag,
                    excludeValue,
                    groupFlag,
                    groupValue};

    auto options = parseArguments(9, argv);
    check(options.listTests);
    check(options.withTags);
    check(options.tag == "nightly");
    check(options.excludeTag == "gpu");
    check(options.group == "Net");
    check(options.test.empty());

    auto defaults = parseArguments(1, argv);
    check(!defaults.listTests && !defaults.withTags);
    check(defaults.tag.empty() && defaults.excludeTag.empty());
};
