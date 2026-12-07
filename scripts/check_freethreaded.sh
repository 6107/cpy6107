#!/usr/bin/env bash
# Build the extension for free-threaded CPython 3.14t and run the free-threading tests.
#
#   docker/run.sh bash scripts/check_freethreaded.sh
#
# The robotpy `wpilib` wheels have no cp314t build, so only the robotpy-native wheels (which are
# ABI-independent) are installed; the extension is loaded straight from the build tree, bypassing
# the cpy6107 package (whose __init__ imports wpilib). Needs uv (installed on demand) and network.
set -euo pipefail

wpilib="${CPY6107_WPILIB_VERSION:-2027.0.0a8}"
venv="${CPY6107_FT_VENV:-/tmp/cpy6107-ft}"
build="${CPY6107_FT_BUILD:-build/freethreaded}"

command -v uv >/dev/null || pip install -q uv
[[ -x "$venv/bin/python" ]] || uv venv -q --python 3.14t "$venv"
uv pip install -q --python "$venv/bin/python" --prerelease allow \
    "robotpy-native-wpilib==$wpilib" "robotpy-native-wpihal==$wpilib" \
    "robotpy-native-wpimath==$wpilib" "robotpy-native-wpiutil==$wpilib" \
    "robotpy-native-ntcore==$wpilib" "robotpy-native-wpinet==$wpilib" \
    "robotpy-native-datalog==$wpilib" robotpy-native-tunables robotpy-native-telemetry \
    nanobind scikit-build-core pytest

export CPY6107_PYTHON="$venv/bin/python"
cmake -S . -B "$build" -G Ninja -DCMAKE_BUILD_TYPE=Debug -DCPY6107_BUILD_PYTHON=ON \
    -DCPY6107_BUILD_TESTS=OFF -DCPY6107_WARNINGS_AS_ERRORS=ON
cmake --build "$build" --target _cpy6107

CPY6107_EXT="$(ls "$build"/_cpy6107*.so)"
native="$venv/lib/python3.14t/site-packages/native"
CPY6107_HAL_LIB="$native/wpihal/lib/libwpiHal.so"
LD_LIBRARY_PATH="$(printf '%s:' "$native"/*/lib)${LD_LIBRARY_PATH:-}"
export CPY6107_EXT CPY6107_HAL_LIB LD_LIBRARY_PATH
"$venv/bin/python" -X faulthandler -m pytest -o addopts="" -q -p no:cacheprovider \
    tests/python/test_free_threading.py
