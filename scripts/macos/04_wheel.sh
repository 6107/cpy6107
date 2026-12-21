#!/usr/bin/env bash
# Step 4: build a wheel, install it into a pristine venv (no source tree on the import path) and run
# the Python tests against it. This is what a team installing the macOS wheel would get, and it
# exercises the @loader_path rpath to the robotpy libraries.
#
#   scripts/macos/04_wheel.sh <3.14|3.15>
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

ver="${1:?usage: 04_wheel.sh <3.14|3.15>}"
venv="$(venv_dir "$ver")"
tag="py$ver"
cptag="cp${ver/./}"
wpilib="$(wpilib_version)"
out="$MAC_ROOT/dist-macos/$ver"
clean_venv="$MAC_ROOT/.venv-macos-clean-$ver"
cd "$MAC_ROOT" || exit 1

[[ -x "$venv/bin/python" ]] || { skip_step "04-$tag" "no venv; run 02_setup_python.sh $ver"; exit 1; }

build_wheel() {
    source "$venv/bin/activate"
    rm -rf "$out" _skbuild
    pip wheel . --no-build-isolation --no-deps -w "$out" -v || return 1
    ls -la "$out"
}

inspect_wheel() {
    local whl so tmp
    whl="$(ls "$out"/cpy6107-*-"$cptag"-*.whl | head -1)"
    echo "wheel: $whl"
    case "$whl" in
        *macosx*) echo "platform tag is macOS: ok" ;;
        *) echo "unexpected platform tag"; return 1 ;;
    esac
    tmp="$(mktemp -d)"
    unzip -q "$whl" -d "$tmp"
    unzip -l "$whl"
    so="$(find "$tmp" -name '_cpy6107*.so' | head -1)"
    [[ -n "$so" ]] || { echo "no extension in wheel"; return 1; }
    lipo -info "$so"
    otool -L "$so"
    echo "-- LC_RPATH"
    otool -l "$so" | grep -A2 LC_RPATH | grep path
    otool -l "$so" | grep -A2 LC_RPATH | grep -q '@loader_path/../native/' || { echo "no @loader_path rpath to native/ found"; return 1; }
    rm -rf "$tmp"
}

install_clean() {
    rm -rf "$clean_venv"
    "$venv/bin/python" -m venv "$clean_venv" || return 1
    source "$clean_venv/bin/activate"
    pip install -q --upgrade pip
    pip install -q --pre "$out"/cpy6107-*-"$cptag"-*.whl pytest pytest-cov || return 1
    pip list 2>/dev/null | grep -i -E '^(cpy6107|wpilib) '
    cd /tmp && python -c "import cpy6107, cpy6107._cpy6107 as m; print(cpy6107.__file__); print(m.TimedCommandRobot)"
}

run_tests() {
    source "$clean_venv/bin/activate"
    local t
    t="$(mktemp -d)"
    cp -R "$MAC_ROOT/tests/python" "$t/tests"
    cd "$t/tests" && python -m pytest -q -p no:cacheprovider --no-cov .
}

run_step "04-$tag-build-wheel" build_wheel || exit 1
run_step "04-$tag-inspect-wheel" inspect_wheel
run_step "04-$tag-install-clean" install_clean || exit 1
run_step "04-$tag-pytest-wheel" run_tests
