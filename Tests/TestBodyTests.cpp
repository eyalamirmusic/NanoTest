#include <NanoTest/NanoTest.h>
#include <NanoTest/Registry.h>

#include <functional>
#include <memory>
#include <source_location>
#include <string>
#include <string_view>

using namespace nano;

// Every form of test body and check call that NanoTest accepts.
namespace
{
int liveTrackers = 0;

struct Tracker
{
    Tracker() { ++liveTrackers; }
    Tracker(const Tracker& other)
        : value(other.value)
    {
        ++liveTrackers;
    }
    Tracker(Tracker&& other) noexcept
        : value(other.value)
    {
        ++liveTrackers;
    }
    ~Tracker() { --liveTrackers; }

    void operator()() const { check(value == 42, "functor state kept"); }

    int value = 42;
};

void freeFunction()
{
    check(true);
}

int freeFunctionReturningInt()
{
    check(true);
    return 1;
}
} // namespace

auto captureless = test("Body/Captureless") = [] { check(1 + 1 == 2); };

auto noexceptLambda = test("Body/NoexceptLambda") = []() noexcept { check(true); };

auto genericLambda =
    test("Body/GenericLambda") = [](auto... args) { check(sizeof...(args) == 0); };

auto returnsValue = test("Body/ReturnsValue") = []
{
    check(true);
    return 3;
};

auto withCapture = test("Body/WithCapture") = [s = std::string("hello")]
{ check(s == "hello", "captured string survives registration"); };

auto mutableLambda = test("Body/MutableLambda") = [calls = 0]() mutable
{
    ++calls;
    check(calls == 1, "state lives in the registered copy");
};

auto moveOnlyCapture = test("Body/MoveOnlyCapture") = [p = std::make_unique<int>(5)]
{ check(p != nullptr && *p == 5); };

auto functorPrvalue = test("Body/FunctorPrvalue") = Tracker();

const auto constFunctor = Tracker();
auto functorConstLvalue = test("Body/FunctorConstLvalue") = constFunctor;

auto lambdaLvalue = [n = 7] { check(n == 7); };
auto lambdaFromLvalue = test("Body/LambdaLvalue") = lambdaLvalue;

auto functionPointer = test("Body/FunctionPointer") = &freeFunction;

auto functionName = test("Body/FunctionName") = freeFunction;

auto functionReturningInt = test("Body/FunctionReturningInt") =
    &freeFunctionReturningInt;

auto stdFunctionPrvalue = test("Body/StdFunctionPrvalue") =
    std::function<void()>([] { check(true); });

const auto stdFunctionObject = std::function<void()>([] { check(true); });
auto stdFunctionLvalue = test("Body/StdFunctionLvalue") = stdFunctionObject;

auto direct = test("Body/Direct", [n = 7] { check(n == 7); });

auto directCaptureless = test("Body/DirectCaptureless", [] { check(true); });

auto directFunctionPointer = test("Body/DirectFunctionPointer", &freeFunction);

auto directStdFunction =
    test("Body/DirectStdFunction", std::function<void()>([] { check(true); }));

auto checkForms = test("Check/AllForms") = []
{
    auto message = std::string("std::string message");
    auto view = std::string_view("string_view message");

    check(true);
    check(true, "literal message");
    check(true, message);
    check(true, view);
    check(true, "");
    check(true, std::source_location::current());
    check(true, "with location", std::source_location::current());
    check(true, {}, std::source_location::current());
};

auto bodiesAreOwned = test("Ownership/RegistryOwnsAndDestroysBodies") = []
{
    auto before = liveTrackers;

    {
        auto registry = Registry();
        registry.add("Functor", Tracker());
        check(liveTrackers == before + 1, "registry keeps one copy");
        check(registry.run() == 0);
    }

    check(liveTrackers == before, "body destroyed with the registry");
};

auto movedBodyRunsOnce = test("Ownership/MovedBodyRunsOnce") = []
{
    auto calls = 0;
    auto body = TestBody([&calls] { ++calls; });
    auto moved = TestBody(static_cast<TestBody&&>(body));

    moved();
    check(calls == 1);
};

#if __cpp_exceptions
auto nullFunctionPointerFails = test("Ownership/NullFunctionPointerFails") = []
{
    auto registry = Registry();
    void (*nothing)() = nullptr;
    registry.add("Null", nothing);
    registry.add("Empty", std::function<void()>());

    check(registry.run({.test = "Null", .listTests = false, .group = {}}) == 1);
    check(registry.run({.test = "Empty", .listTests = false, .group = {}}) == 1);
};
#endif

// Compiled but not run: the run() call forms a custom main may use.
[[maybe_unused]] static int runForms(int argc, char* argv[])
{
    auto options = RunOptions();
    options.listTests = true;

    return run(argc, argv) + run(options)
           + run({.test = "Body/Direct", .listTests = false, .group = {}})
           + run({.test = {}, .listTests = false, .group = "Body"});
}

int main(int argc, char* argv[])
{
    return run(argc, argv);
}
