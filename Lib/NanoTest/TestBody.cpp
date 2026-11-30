#include "TestBody.h"

#include <cstdlib>
#include <functional>

namespace nano
{

TestBody::TestBody(TestBody&& other) noexcept
    : function(other.function)
    , object(other.object)
    , invoke(other.invoke)
    , destroy(other.destroy)
{
    other.function = nullptr;
    other.object = nullptr;
}

TestBody::~TestBody()
{
    if (object != nullptr)
        destroy(object);
}

void TestBody::operator()()
{
    if (function != nullptr)
        function();
    else if (object != nullptr)
        invoke(object);
    else
    {
        // A null function pointer, as an empty std::function would report it.
#if __cpp_exceptions
        throw std::bad_function_call();
#else
        std::abort();
#endif
    }
}

} // namespace nano
