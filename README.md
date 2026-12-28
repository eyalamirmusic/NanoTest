# NanoTest

A minimal C++20/CMake testing library.
One header, one assertion, automatic CTest integration.

Macro-free by design.

## Quick Start

**tests.cpp:**

```cpp
#include <NanoTest/NanoTest.h>

using namespace nano;

auto addition = test("Addition") = []
{
    check(2 + 2 == 4);
};
```

Using `using namespace nano;` keeps test files expressive and free of repetitive prefixes.

## CMake Integration

**CMakeLists.txt:**

```cmake
cmake_minimum_required(VERSION 3.21)
project(NanoTestExample)

set(CMAKE_CXX_STANDARD 20)

include(FetchContent)

FetchContent_Declare(
        NanoTest
        GIT_REPOSITORY https://github.com/eyalamirmusic/NanoTest.git
        GIT_TAG v1.0.0
)

FetchContent_MakeAvailable(NanoTest)

enable_testing()
nano_add_executable(MyTests SOURCES tests.cpp)
```

`nano_add_executable` creates a test executable with a generated `main()`, links NanoTest, and registers each test case individually with CTest. You can also link your own libraries using `TARGETS`:

```cmake
nano_add_executable(MyTests SOURCES tests.cpp TARGETS MyLib)
```

### Custom `main()`

By default, `nano_add_executable` provides a `main()` that calls `nano::run`. If you need custom setup before running tests, pass `NO_MAIN` and write your own:

```cmake
nano_add_executable(MyTests SOURCES tests.cpp NO_MAIN)
```

```cpp
int main(int argc, char* argv[])
{
    // custom setup ...
    return nano::run(argc, argv);
}
```

### Setting up an existing target

Use `nano_setup_target` to set up a target you've already created with `add_executable`. This links NanoTest (without a generated `main()`) and discovers tests:

```cmake
add_executable(MyTests tests.cpp)
nano_setup_target(MyTests TARGETS MyLib)
```

Pass `WITH_MAIN` if you want the generated `main()`:

```cmake
add_executable(MyTests tests.cpp)
nano_setup_target(MyTests WITH_MAIN)
```

Both functions also accept `TEST_PREFIX` to namespace CTest entries when test names might collide across targets:

```cmake
nano_add_executable(MyTests SOURCES tests.cpp TEST_PREFIX "MyTests:")
```

### Grouping CTest entries

By default every test case is its own CTest entry and runs in its own process.
When process startup dominates — a test `main()` that brings up an event loop
or a GPU device, say — pass `GROUP_BY` to run several cases per process:

```cmake
nano_add_executable(MyTests SOURCES tests.cpp GROUP_BY PREFIX)
```

| `GROUP_BY` | CTest entries | Each runs |
|---|---|---|
| `CASE` (default) | one per case, named after it | `MyTests --test <name>` |
| `PREFIX` | one per first `/`-separated name segment, named after it | `MyTests --test-group <segment>` |
| `EXECUTABLE` | one for the whole executable, named after the target | `MyTests` |

With `PREFIX`, the cases `Net`, `Net/get` and `Net/Socket/open` are the one
entry `Net`. A failing case does not stop the rest of its group; the entry
fails, and its output marks each case `PASS` or `FAIL` and ends with the list
of failed cases. Discovery runs after every build, so the groups follow the
names as cases are added and removed.

To switch every executable in a project at once, set `NANO_TEST_GROUP_BY`
before the calls; an explicit `GROUP_BY` still wins:

```cmake
set(NANO_TEST_GROUP_BY PREFIX)
```

### Test properties

`PROPERTIES` sets CTest properties on every entry a call creates, whichever
grouping it uses. List values are passed whole:

```cmake
nano_add_executable(MyTests SOURCES tests.cpp GROUP_BY PREFIX
    PROPERTIES LABELS gpu TIMEOUT 120 RESOURCE_LOCK "display;clipboard")
```

To set properties on particular entries, write `set_tests_properties` calls
into a file and append it to the directory's `TEST_INCLUDE_FILES` after the
`nano_*` call, so the entries exist when it runs. Name the entries as CTest
will: the case name under `CASE`, the first segment under `PREFIX`, both
after any `TEST_PREFIX`. The list of entry names is in the CTest-time
variable `<TARGET>_TESTS`.

Build and run:

```bash
cmake -B build && cmake --build build && ctest --test-dir build
```

```
1/1 Test #1: Addition .....   Passed    0.00 sec
```

Each test is automatically discovered and registered with CTest. Until an
executable's first build, CTest has one entry for it, named after the target,
which fails and says that the target has not been built.

### Running Tests

```bash
# Run all tests
ctest --test-dir build --output-on-failure

# Run a single test by name
./build/MyTests --test Addition

# Run a group: the test named Net and every test under Net/
./build/MyTests --test-group Net

# Run only tests tagged nightly, or everything except them
./build/MyTests --tag nightly
./build/MyTests --exclude-tag nightly

# List all registered tests
./build/MyTests --list-tests

# List them with their tags: "name<TAB>tag1;tag2" (nothing after the tab if untagged)
./build/MyTests --list-tests --with-tags
```

`--tag` and `--exclude-tag` narrow whatever `--test` / `--test-group` select.
`--list-tests` always lists every registered test, ignoring the filters.

### Tags

Tests can carry text tags. `nano::Tags::nightly()` is the built-in tag for
long tests meant for nightly runs; any other text works too:

```cpp
auto bigDownload = nano::test("Net/BigDownload", nano::Tags::nightly()) = [] { /*...*/ };
auto hugeScene = nano::test("Render/HugeScene", nano::Tags::nightly().add("gpu")) = [] { /*...*/ };
auto shader = nano::test("Render/Shader", nano::Tags {"gpu", "slow"}, [] { /*...*/ });
```

A test keeps up to 8 tags; empty and duplicate tags, and any past the 8th, are
ignored. Tags should not contain `;`, tabs or newlines.

### Nightly tests in CI

Discovery turns each test's tags into CTest `LABELS`. Tests can also be
tagged from CMake by name, without touching the C++: `TAG <label> MATCHING
<regex>` (repeatable) labels every test whose name, without `TEST_PREFIX`,
matches the regex, and `NIGHTLY_MATCHING <regex>` is short for
`TAG nightly MATCHING <regex>`:

```cmake
nano_add_executable(MyTests SOURCES tests.cpp
    NIGHTLY_MATCHING "/Slow/|Huge"
    TAG gpu MATCHING "^Render/")
```

Then run everything but the nightly tests on pull requests, and everything
nightly:

```bash
ctest --test-dir build -LE nightly   # pull requests
ctest --test-dir build               # nightly
ctest --test-dir build -L nightly    # only the nightly tests
```

Labels from C++ tags, from patterns and from `PROPERTIES LABELS` are merged,
without duplicates. Under `GROUP_BY PREFIX` or `EXECUTABLE`, an entry whose
cases all carry the same labels gets those labels; if they differ (say,
`Net/BigDownload` is nightly but `Net/Get` isn't), that group's cases are
registered one entry each, as under `CASE`, so that `-LE nightly` never runs
a nightly case. These keywords work on `nano_add_executable`,
`nano_setup_target` and `nano_discover_tests`; when cross-compiling, the
single entry gets no labels.

## Cross-Compilation

NanoTest builds on iOS, Emscripten, and other cross-compilation targets. Test discovery is automatically skipped when cross-compiling, falling back to a single CTest entry per executable.

## API Reference

| Function | Description |
|---|---|
| `nano::test(name) = body` | Register a test case |
| `nano::test(name, tags) = body` | Register a tagged test case (`nano::Tags`) |
| `nano::check(expr)` | Assert that an expression is true |
| `nano::check(expr, message)` | Same, printing `message` if it fails |
| `nano::run(argc, argv)` | Run tests, supports `--list-tests [--with-tags]`, `--test <name>`, `--test-group <name>`, `--tag <tag>` and `--exclude-tag <tag>` |

`NanoTest.h` keeps its includes small: it does not pull in `<functional>`
(nor, through it, `<string>`, `<vector>` and others on some standard
libraries), so include the std headers your tests use.

## Requirements

- C++20
- CMake 3.21+

## License

[MIT](LICENSE.txt)
