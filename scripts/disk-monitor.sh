#!/usr/bin/env bash
# =============================================================================
# disk-monitor.sh
# Monitors disk usage. When threshold is exceeded, compresses old logs
# and archives them to free space. Sends structured log output.
# Usage: ./disk-monitor.sh [threshold%] [target-dir] [archive-dir]
# Example: ./disk-monitor.sh 80 /var/log /var/log/archive
# =============================================================================

set -euo pipefail

# ── Config ────────────────────────────────────────────────────────────────────
THRESHOLD="${1:-80}"
TARGET_DIR="${2:-/var/log}"
ARCHIVE_DIR="${3:-/var/log/archive}"
LOG_FILE="/var/log/disk-monitor.log"
MAX_AGE_DAYS=30
TOP_N=5

# ── Helpers ───────────────────────────────────────────────────────────────────
log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') [$1] $2" | tee -a "$LOG_FILE"
}

get_usage() {
    df -h "$1" | awk 'NR==2 {gsub(/%/,"",$5); print $5}'
}

# ── Main ──────────────────────────────────────────────────────────────────────
mkdir -p "$ARCHIVE_DIR"

log "INFO" "=== Disk monitor run started ==="
log "INFO" "Target: $TARGET_DIR | Threshold: ${THRESHOLD}% | Max age: ${MAX_AGE_DAYS} days"

# Current usage
usage=$(get_usage "$TARGET_DIR")
log "INFO" "Current disk usage on $TARGET_DIR: ${usage}%"

# Top N heaviest directories
log "INFO" "Top $TOP_N heaviest directories in $TARGET_DIR:"
du -sh "$TARGET_DIR"/*/ 2>/dev/null | sort -rh | head -"$TOP_N" | while read -r size dir; do
    log "INFO" "  $size  $dir"
done

# Check threshold
if (( usage < THRESHOLD )); then
    log "INFO" "Usage ${usage}% is below threshold ${THRESHOLD}% — no action needed"
    exit 0
fi

log "WARN" "Usage ${usage}% exceeds threshold ${THRESHOLD}% — starting cleanup"

# Find and compress old log files
cleaned=0
while IFS= read -r -d '' file; do
    if gzip -9 "$file" 2>/dev/null; then
        mv "${file}.gz" "$ARCHIVE_DIR/"
        log "INFO" "Compressed and archived: $file"
        (( cleaned++ ))
    fi
done < <(find "$TARGET_DIR" -maxdepth 2 -name "*.log" -mtime +"$MAX_AGE_DAYS" -print0 2>/dev/null)

log "INFO" "Cleanup complete — $cleaned files archived"

# Post-cleanup usage
new_usage=$(get_usage "$TARGET_DIR")
log "INFO" "Disk usage after cleanup: ${new_usage}%"

if (( new_usage >= THRESHOLD )); then
    log "WARN" "Disk still above threshold after cleanup — manual review needed"
fi

log "INFO" "=== Disk monitor run complete ==="
