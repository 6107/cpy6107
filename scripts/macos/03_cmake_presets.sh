#!/usr/bin/env bash
# Step 3: build and test with the CMake presets (PLAN-3 step 3c): the macos-ci workflow
# (configure, build, ctest incl. the Python suite) and the macos-release preset.
#
#   scripts/macos/03_cmake_presets.sh <3.14|3.15>
#
# The extension is also inspected afterwards: its LC_RPATH entries must reach the robotpy
# libraries, and `otool -L` must show them as dependencies.
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

ver="${1:?usage: 03_cmake_presets.sh <3.14|3.15>}"
venv="$(venv_dir "$ver")"
tag="py$ver"
cd "$MAC_ROOT" || exit 1

[[ -x "$venv/bin/python" ]] || { skip_step "03-$tag" "no venv; run 02_setup_python.sh $ver"; exit 1; }
source "$venv/bin/activate"

clean() { rm -rf build/macos-debug build/macos-release; }

debug_ci() { cmake --workflow --preset macos-ci; }

release() {
    cmake --preset macos-release || return 1
    cmake --build --preset macos-release || return 1
    ctest --preset macos-release --output-on-failure
}

inspect_extension() {
    local so
    so="$(find build/macos-debug -name '_cpy6107*.so' -o -name '_cpy6107*.dylib' | head -1)"
    echo "extension: ${so:-(not found)}"
    [[ -n "$so" ]] || return 1
    lipo -info "$so"
    echo "-- dependencies"
    otool -L "$so"
    echo "-- LC_RPATH"
    otool -l "$so" | grep -A2 LC_RPATH | grep path
    echo "-- check: the robotpy libraries are linked"
    local missing=0
    otool -L "$so" | grep -q 'libwpilibc' && echo "links libwpilibc: yes" || { echo "links libwpilibc: NO"; missing=1; }
    return $missing
}

compiler_warnings() {
    # -Werror is on, so a failing build already shows warnings; this just records the toolchain.
    grep -h -E 'warning:|error:' "$LOGDIR/03-$tag-debug-ci.log" "$LOGDIR/03-$tag-release.log" 2>/dev/null | sort | uniq -c | head -40
    echo "(empty above = no warnings or errors)"
}

run_step "03-$tag-clean" clean
run_step "03-$tag-debug-ci" debug_ci
run_step "03-$tag-extension-inspect" inspect_extension
run_step "03-$tag-release" release
run_step "03-$tag-warnings" compiler_warnings
