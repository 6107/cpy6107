#!/usr/bin/env bash
# Step 1: record the machine and toolchain, check prerequisites, snapshot the source tree.
#
#   scripts/macos/01_environment.sh
#
# Needs Xcode Command Line Tools (Apple clang). cmake/ninja are installed into the venvs by step 2,
# so Homebrew is not required.
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

env_report() {
    echo "date:        $(date)"
    echo "user:        $(whoami)   host: $(hostname)"
    echo "uname:       $(uname -a)"
    echo "arch:        $(uname -m)   (arm64 expected on Apple Silicon)"
    sw_vers 2>&1
    echo "xcode-select: $(xcode-select -p 2>&1)"
    echo "--- compiler"
    clang++ --version 2>&1
    echo "--- sdk"
    xcrun --show-sdk-path 2>&1
    xcrun --show-sdk-version 2>&1
    echo "--- tools on PATH"
    for t in python3 python3.14 python3.15 uv cmake ninja git brew otool lipo install_name_tool shasum; do
        printf '%-18s %s\n' "$t" "$(command -v "$t" || echo '(not found)')"
    done
    echo "--- python versions"
    for t in python3 python3.14 python3.15; do
        command -v "$t" >/dev/null && echo "$t: $("$t" -VV 2>&1 | tr '\n' ' ')"
    done
    echo "--- project"
    echo "root:        $MAC_ROOT"
    grep -m1 '^version' "$MAC_ROOT/pyproject.toml"
    echo "wpilib pin:  $(wpilib_version)"
    if [[ -d "$MAC_ROOT/.git" ]]; then
        git -C "$MAC_ROOT" log -1 --oneline 2>&1
        git -C "$MAC_ROOT" status --short 2>&1 | head -50
    else
        echo "(no .git directory: source was copied)"
    fi
}

check_prereqs() {
    local ok=0
    xcode-select -p >/dev/null 2>&1 || { echo "MISSING: Xcode Command Line Tools (xcode-select --install)"; ok=1; }
    command -v clang++ >/dev/null || { echo "MISSING: clang++"; ok=1; }
    local major
    major="$(clang++ --version 2>/dev/null | grep -o 'clang version [0-9]*' | grep -o '[0-9]*$' | head -1)"
    echo "Apple clang major version: ${major:-unknown} (C++23 needs a recent one; 16+ expected)"
    if ! command -v python3.14 >/dev/null && ! command -v python3.15 >/dev/null && ! command -v uv >/dev/null; then
        echo "MISSING: python3.14 or python3.15 (or uv, which can fetch one): install from python.org, pyenv or uv"
        ok=1
    fi
    [[ "$(uname -s)" == "Darwin" ]] || { echo "NOT macOS: uname -s is $(uname -s)"; ok=1; }
    return $ok
}

snapshot() {
    source_manifest >"$LOGDIR/manifest-before.sha256"
    wc -l <"$LOGDIR/manifest-before.sha256"
}

run_step 01-environment env_report
run_step 01-prerequisites check_prereqs
run_step 01-manifest snapshot
