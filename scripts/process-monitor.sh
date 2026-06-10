#!/usr/bin/env bash
# =============================================================================
# process-monitor.sh
# Monitors a target process. If it dies, restarts it and logs the event.
# Usage: ./process-monitor.sh <process-name> <start-command>
# Example: ./process-monitor.sh nginx "systemctl start nginx"
# =============================================================================

set -euo pipefail

# ── Config ────────────────────────────────────────────────────────────────────
PROCESS_NAME="${1:-nginx}"
START_CMD="${2:-systemctl start nginx}"
LOG_FILE="/var/log/process-monitor.log"
CHECK_INTERVAL=30
MAX_RESTARTS=5
RESTART_WINDOW=300   # seconds — reset counter after this period

# ── Helpers ───────────────────────────────────────────────────────────────────
log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') [$1] $2" | tee -a "$LOG_FILE"
}

is_running() {
    # kill -0 sends no signal — just checks if PID exists
    local pid
    pid=$(pgrep -x "$PROCESS_NAME" 2>/dev/null | head -1)
    [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null
}

get_pid() {
    pgrep -x "$PROCESS_NAME" 2>/dev/null | head -1
}

# ── Main loop ─────────────────────────────────────────────────────────────────
log "INFO" "Starting monitor for process: $PROCESS_NAME"
log "INFO" "Check interval: ${CHECK_INTERVAL}s | Max restarts: $MAX_RESTARTS in ${RESTART_WINDOW}s"

restart_count=0
window_start=$(date +%s)

while true; do
    now=$(date +%s)

    # Reset restart counter after the window expires
    if (( now - window_start > RESTART_WINDOW )); then
        restart_count=0
        window_start=$now
    fi

    if is_running; then
        log "INFO" "Process '$PROCESS_NAME' is healthy (PID: $(get_pid))"
    else
        log "WARN" "Process '$PROCESS_NAME' is NOT running"

        if (( restart_count >= MAX_RESTARTS )); then
            log "ERROR" "Max restarts ($MAX_RESTARTS) reached in ${RESTART_WINDOW}s — giving up"
            log "ERROR" "Manual intervention required for: $PROCESS_NAME"
            exit 1
        fi

        log "INFO" "Attempting restart #$((restart_count + 1))..."
        if eval "$START_CMD"; then
            sleep 3
            if is_running; then
                log "INFO" "Restart successful — PID: $(get_pid)"
                (( restart_count++ ))
            else
                log "ERROR" "Restart command ran but process still not found"
                (( restart_count++ ))
            fi
        else
            log "ERROR" "Restart command failed: $START_CMD"
            (( restart_count++ ))
        fi
    fi

    sleep "$CHECK_INTERVAL"
done
