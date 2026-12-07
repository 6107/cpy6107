#!/usr/bin/env bash
# Download the aarch64 robotpy-native wheels and unpack them into a `native` directory that
# ROBOTPY_NATIVE_DIR can point at, for cross-compiling the framework library for SystemCore.
#
#   scripts/fetch_aarch64_native.sh [wpilib version] [output dir]
#   cmake --preset systemcore-arm64 -DROBOTPY_NATIVE_DIR=<output dir>/native
#
# Needs a Python with pip. Defaults: 2027.0.0a8, build/aarch64-native.
set -euo pipefail

version="${1:-2027.0.0a8}"
out="${2:-build/aarch64-native}"
python="${CPY6107_PYTHON:-python3}"

rm -rf "$out"
mkdir -p "$out/wheels"
"$python" -m pip download --quiet --pre --only-binary=:all: --no-deps \
    --platform manylinux_2_41_aarch64 --platform manylinux_2_39_aarch64 --platform manylinux_2_34_aarch64 --platform manylinux_2_28_aarch64 --platform manylinux2014_aarch64 --python-version 3.14 --dest "$out/wheels" \
    "robotpy-native-wpilib==${version}" "robotpy-native-wpihal==${version}" \
    "robotpy-native-wpimath==${version}" "robotpy-native-wpiutil==${version}" \
    "robotpy-native-ntcore==${version}" "robotpy-native-wpinet==${version}" \
    "robotpy-native-datalog==${version}" "robotpy-native-tunables==${version}" \
    "robotpy-native-telemetry==${version}"
for wheel in "$out"/wheels/*.whl; do
    "$python" -m zipfile -e "$wheel" "$out"
done
echo "aarch64 native libraries: $out/native"
