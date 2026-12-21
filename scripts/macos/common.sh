#!/usr/bin/env bash
# Shared helpers for the macOS verification scripts. Source this file; do not run it.
#
# Every script writes into one log directory ($CPY6107_MAC_LOGS, default macos-logs/<timestamp>)
# and records one line per step in $LOGDIR/results.tsv: <step>, <PASS|FAIL|SKIP>, <rc>, <note>.

set -u

MAC_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export MAC_ROOT

if [[ -z "${CPY6107_MAC_LOGS:-}" ]]; then
    CPY6107_MAC_LOGS="$MAC_ROOT/macos-logs/$(date +%Y%m%d-%H%M%S)"
fi
export CPY6107_MAC_LOGS
LOGDIR="$CPY6107_MAC_LOGS"
mkdir -p "$LOGDIR"
RESULTS="$LOGDIR/results.tsv"
touch "$RESULTS"

say() { printf '\n==> %s\n' "$*" | tee -a "$LOGDIR/console.log"; }

# run_step <name> <command...>: run the command, write its output to $LOGDIR/<name>.log and record
# the result. Never aborts the caller, so one failure does not hide the results of later steps.
run_step() {
    local name="$1"; shift
    local log="$LOGDIR/$name.log"
    say "$name: $*"
    {
        echo "# $(date '+%Y-%m-%d %H:%M:%S')  cwd=$PWD"
        echo "# command: $*"
    } >"$log"
    "$@" >>"$log" 2>&1
    local rc=$?
    local status=PASS
    [[ $rc -eq 0 ]] || status=FAIL
    printf '%s\t%s\t%s\t\n' "$name" "$status" "$rc" >>"$RESULTS"
    echo "    $status (rc=$rc), log: $log" | tee -a "$LOGDIR/console.log"
    if [[ $rc -ne 0 ]]; then
        echo "    last lines:" | tee -a "$LOGDIR/console.log"
        tail -n 15 "$log" | sed 's/^/      /' | tee -a "$LOGDIR/console.log"
    fi
    return $rc
}

skip_step() {
    printf '%s\tSKIP\t-\t%s\n' "$1" "$2" >>"$RESULTS"
    say "$1: SKIP ($2)"
}

# wpilib pin from pyproject.toml, e.g. 2027.1.0b1
wpilib_version() {
    grep -m1 -o 'wpilib==[^"]*' "$MAC_ROOT/pyproject.toml" | cut -d= -f3
}

# Virtual environment for one Python minor version (<ver> is e.g. 3.15).
venv_dir() { echo "$MAC_ROOT/.venv-macos-$1"; }

# Path list of source files that matter, for the before/after manifest.
source_manifest() {
    (cd "$MAC_ROOT" && find . -type f \
        -not -path './.git/*' -not -path './build*' -not -path './.venv*' -not -path './dist*' \
        -not -path './macos-logs/*' -not -path './macos-logs*.tar.gz' -not -path '*/__pycache__/*' \
        -not -path './.mypy_cache/*' -not -path './.pytest_cache/*' -not -path './.ruff_cache/*' \
        -not -path './_skbuild/*' -not -path '*.egg-info/*' \
        -not -name '.DS_Store' -not -name '*.pyc' -not -name '.coverage' \
        -not -path './.idea/*' -not -path './.vscode/*' \
        -print | LC_ALL=C sort | tr '\n' '\0' | xargs -0 shasum -a 256)
}
