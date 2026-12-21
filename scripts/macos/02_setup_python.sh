#!/usr/bin/env bash
# Step 2: create a venv for one Python version, install the robotpy wheels and build tools, and
# inspect the native libraries (architecture, install names, rpaths).
#
#   scripts/macos/02_setup_python.sh <3.14|3.15> [path-to-python]
#
# Verifies that the macOS wheels for wpilib (the pinned beta) exist for this interpreter.
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

ver="${1:?usage: 02_setup_python.sh <3.14|3.15> [python]}"
py="${2:-}"
venv="$(venv_dir "$ver")"
tag="py$ver"
wpilib="$(wpilib_version)"

find_python() {
    if [[ -n "$py" ]]; then echo "$py"; return; fi
    command -v "python$ver" || true
}

create_venv() {
    rm -rf "$venv"
    local interp
    interp="$(find_python)"
    if [[ -n "$interp" ]]; then
        echo "using $interp ($("$interp" -VV))"
        "$interp" -m venv "$venv"
    elif command -v uv >/dev/null; then
        echo "no python$ver on PATH; using uv to provide it"
        uv venv --seed --python "$ver" "$venv"
    else
        echo "no python$ver found and no uv; pass the interpreter path as the 2nd argument"
        return 1
    fi
}

install_packages() {
    source "$venv/bin/activate" || return 1
    python -VV
    python -m pip install --upgrade pip || return 1
    python -m pip install --pre "wpilib==$wpilib" nanobind scikit-build-core pytest pytest-cov cmake ninja || return 1
    python -m pip list
    echo "--- platform tags this interpreter accepts (macosx entries)"
    python -m pip debug --verbose 2>&1 | grep -i macosx | head -5
    echo "--- tool versions"
    cmake --version | head -1
    ninja --version
    python -c "import nanobind; print('nanobind', nanobind.__version__)"
}

inspect_native() {
    source "$venv/bin/activate" || return 1
    local native
    native="$(python -c "import sysconfig,os;print(os.path.join(sysconfig.get_paths()['purelib'],'native'))")"
    echo "native dir: $native"
    ls "$native" || return 1
    local lib
    for lib in "$native"/*/lib/*.dylib; do
        echo "=== $lib"
        lipo -info "$lib" 2>&1
        echo "-- id / dependencies"
        otool -L "$lib" 2>&1 | head -12
        echo "-- LC_RPATH"
        otool -l "$lib" 2>&1 | grep -A2 LC_RPATH | grep path
    done
    echo "wpilibc present: $(ls "$native"/wpilib/lib/*wpilibc*.dylib 2>&1)"
}

run_step "02-$tag-venv" create_venv || exit 1
run_step "02-$tag-install" install_packages || exit 1
run_step "02-$tag-native-libs" inspect_native
