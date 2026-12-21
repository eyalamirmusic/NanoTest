#include <NanoTest/NanoTest.h>

using namespace nano;

// Cases for the label checks in CheckDiscovery.cmake. The targets built from
// this file add "nightly" to names matching "/Slow/|Huge" and "gpu" to names
// under Render/.
auto plainOne = test("Plain/one") = [] { check(true); };
auto plainTwo = test("Plain/two") = [] { check(true); };
auto uniformOne = test("Uniform/one", Tags::nightly()) = [] { check(true); };
auto uniformSlowTwo = test("Uniform/Slow/two") = [] { check(true); };
auto mixedFast = test("Mixed/fast") = [] { check(true); };
auto mixedHuge = test("Mixed/Huge") = [] { check(true); };
auto renderShader = test("Render/shader", Tags {"gpu"}) = [] { check(true); };
auto renderHuge = test("Render/huge", Tags::nightly()) = [] { check(true); };
auto spacedName = test("Spaced name", Tags {"slow"}) = [] { check(true); };
