#pragma once

namespace nano
{

// An owning, move-only test body that accepts any callable taking no arguments.
// Captureless lambdas and function pointers are kept as a plain function
// pointer; any other callable is moved to the heap and owned until destroyed.
class TestBody
{
public:
    template <typename F>
        requires requires(F& callable) { callable(); }
    TestBody(F callable)
    {
        if constexpr (requires(F& c) { static_cast<void (*)()>(c); })
        {
            function = static_cast<void (*)()>(callable);
        }
        else
        {
            object = new F(static_cast<F&&>(callable));
            invoke = &invokeObject<F>;
            destroy = &destroyObject<F>;
        }
    }

    TestBody(TestBody&& other) noexcept;
    TestBody(const TestBody&) = delete;
    ~TestBody();

    void operator()();

private:
    template <typename F>
    static void invokeObject(void* callable)
    {
        static_cast<void>((*static_cast<F*>(callable))());
    }

    template <typename F>
    static void destroyObject(void* callable)
    {
        delete static_cast<F*>(callable);
    }

    void (*function)() = nullptr;
    void* object = nullptr;
    void (*invoke)(void*) = nullptr;
    void (*destroy)(void*) = nullptr;
};

} // namespace nano
