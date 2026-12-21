#!/usr/bin/env bash
# Download the aarch64 robotpy-native wheels and unpack them into a `native` directory that
# ROBOTPY_NATIVE_DIR can point at, for cross-compiling the framework library for SystemCore.
#
#   scripts/fetch_aarch64_native.sh [wpilib version] [output dir] [python version]
#   cmake --preset systemcore-arm64 -DROBOTPY_NATIVE_DIR=<output dir>/native
#
# Needs a Python with pip. Defaults: 2027.1.0b1, build/aarch64-native, 3.14 (the wheel tag to
# download for; the native libraries are the same for 3.14 and 3.15).
set -euo pipefail

version="${1:-2027.1.0b1}"
out="${2:-build/aarch64-native}"
pyver="${3:-3.14}"
python="${CPY6107_PYTHON:-python3}"

rm -rf "$out"
mkdir -p "$out/wheels"
"$python" -m pip download --quiet --pre --only-binary=:all: --no-deps \
    --platform manylinux_2_41_aarch64 --platform manylinux_2_39_aarch64 --platform manylinux_2_34_aarch64 --platform manylinux_2_28_aarch64 --platform manylinux2014_aarch64 --python-version "$pyver" --dest "$out/wheels" \
    "robotpy-native-wpilib==${version}" "robotpy-native-wpihal==${version}" \
    "robotpy-native-wpimath==${version}" "robotpy-native-wpiutil==${version}" \
    "robotpy-native-ntcore==${version}" "robotpy-native-wpinet==${version}" \
    "robotpy-native-datalog==${version}" "robotpy-native-tunables==${version}" \
    "robotpy-native-telemetry==${version}"
for wheel in "$out"/wheels/*.whl; do
    "$python" -m zipfile -e "$wheel" "$out"
done
echo "aarch64 native libraries: $out/native"
