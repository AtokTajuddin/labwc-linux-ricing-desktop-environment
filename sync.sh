#!/usr/bin/env bash
# Pull the live config from this machine back into the repo (reverse of install.sh).
# Absolute home paths are stored as @HOME@ so the repo stays portable.
set -euo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

while IFS= read -r -d '' f; do
    rel="${f#"$REPO"/home/}"
    live="$HOME/$rel"
    [ -f "$live" ] || { echo "skip (missing live file): $rel"; continue; }
    if grep -Iq . "$live" 2>/dev/null; then
        sed "s#$HOME#@HOME@#g" "$live" > "$f"
    else
        cp -a "$live" "$f"
    fi
done < <(find "$REPO/home" -type f -print0)

cp "$HOME/.local/bin/ricing-apply-dms" "$REPO/scripts/ricing-apply-dms" 2>/dev/null || true
echo "Synced. Review with: git -C \"$REPO\" diff"
