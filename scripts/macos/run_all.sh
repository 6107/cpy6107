#!/usr/bin/env bash
# Run the whole macOS verification and pack the logs.
#
#   scripts/macos/run_all.sh                          # Python 3.14 and 3.15 (whichever are available)
#   scripts/macos/run_all.sh --python 3.15            # one version
#   scripts/macos/run_all.sh --python 3.15=/path/to/python3.15
#
# Copy the macos-logs-<timestamp>.tar.gz it prints (plus any source files you had to change, see
# files-changed-on-mac.txt in the logs) back to the development machine. See docs/MACOS-VERIFICATION.md.
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
versions=()
declare -a paths
while [[ $# -gt 0 ]]; do
    case "$1" in
        --python) versions+=("${2%%=*}"); [[ "$2" == *=* ]] && paths+=("${2%%=*}=${2#*=}"); shift 2 ;;
        *) echo "unknown argument $1"; exit 2 ;;
    esac
done
if [[ ${#versions[@]} -eq 0 ]]; then
    for v in 3.14 3.15; do
        if command -v "python$v" >/dev/null || command -v uv >/dev/null; then versions+=("$v"); fi
    done
fi

export CPY6107_MAC_LOGS="${CPY6107_MAC_LOGS:-$(cd "$here/../.." && pwd)/macos-logs/$(date +%Y%m%d-%H%M%S)}"
mkdir -p "$CPY6107_MAC_LOGS"
echo "logs: $CPY6107_MAC_LOGS"

bash "$here/01_environment.sh"
for v in "${versions[@]}"; do
    interp=""
    for p in "${paths[@]:-}"; do [[ "${p%%=*}" == "$v" ]] && interp="${p#*=}"; done
    if bash "$here/02_setup_python.sh" "$v" $interp; then
        bash "$here/03_cmake_presets.sh" "$v"
        bash "$here/04_wheel.sh" "$v"
    fi
done
bash "$here/05_collect.sh"
