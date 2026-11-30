#!/bin/sh
# CMAKE_CROSSCOMPILING_EMULATOR for Android: pushes a host-built executable
# to the device adb sees and runs it there, passing the arguments through
# and returning its exit code (adb shell protocol v2 forwards it).
#
# Usage: adb-run.sh <executable> [args...]
# Env:   ADB (default: adb), ANDROID_SERIAL (picks the device),
#        NANO_ANDROID_STL (path to libc++_shared.so when built with c++_shared)

adb=${ADB:-adb}
exe=$1
shift

dir=/data/local/tmp/nano-ctest
remote="$dir/$(basename "$exe")"

"$adb" shell mkdir -p "$dir" || exit 1
"$adb" push --sync "$exe" "$remote" >/dev/null || exit 1

if [ -n "$NANO_ANDROID_STL" ]; then
    "$adb" push --sync "$NANO_ANDROID_STL" "$dir/" >/dev/null || exit 1
fi

"$adb" shell chmod 755 "'$remote'" || exit 1

# adb shell joins its arguments into one remote command line, so quote each
# argument for the device's shell: wrap it in '...' and turn every ' into '\''.
command="cd '$dir' && LD_LIBRARY_PATH='$dir' '$remote'"

for arg in "$@"; do
    quoted=$(printf '%s' "$arg" | sed "s/'/'\\\\''/g")
    command="$command '$quoted'"
done

exec "$adb" shell "$command"
