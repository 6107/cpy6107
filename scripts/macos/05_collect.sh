#!/usr/bin/env bash
# Step 5: summarise the results, list files changed on the Mac and pack the logs for copying back.
#
#   scripts/macos/05_collect.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

{
    echo "# macOS verification summary"
    echo
    echo "Generated: $(date)   Host: $(sw_vers -productVersion 2>/dev/null) $(uname -m)"
    echo
    echo "| Step | Result | rc |"
    echo "| --- | --- | --- |"
    while IFS=$'\t' read -r name status rc note; do
        echo "| $name | $status | $rc ${note:+($note)} |"
    done <"$RESULTS"
    echo
    echo "Failures: $(grep -c $'\tFAIL\t' "$RESULTS")   Passes: $(grep -c $'\tPASS\t' "$RESULTS")   Skipped: $(grep -c $'\tSKIP\t' "$RESULTS")"
} >"$LOGDIR/SUMMARY.md"

# Files edited on the Mac (compared with the snapshot taken by step 1)
source_manifest >"$LOGDIR/manifest-after.sha256"
if [[ -f "$LOGDIR/manifest-before.sha256" ]]; then
    diff "$LOGDIR/manifest-before.sha256" "$LOGDIR/manifest-after.sha256" >"$LOGDIR/files-changed-on-mac.diff"
    {
        echo "Files added, changed or removed on the Mac since step 1:"
        diff "$LOGDIR/manifest-before.sha256" "$LOGDIR/manifest-after.sha256" | grep '^[<>]' | awk '{print $3}' | sort -u
    } >"$LOGDIR/files-changed-on-mac.txt"
fi
if [[ -d "$MAC_ROOT/.git" ]]; then
    git -C "$MAC_ROOT" diff >"$LOGDIR/git-diff.patch" 2>&1
fi

archive="$MAC_ROOT/macos-logs-$(basename "$LOGDIR").tar.gz"
tar -czf "$archive" -C "$(dirname "$LOGDIR")" "$(basename "$LOGDIR")"

cat "$LOGDIR/SUMMARY.md"
echo
echo "Logs:    $LOGDIR"
echo "Archive: $archive   <- copy this file (and any changed source files listed in"
echo "         $LOGDIR/files-changed-on-mac.txt) back"
