#!/usr/bin/env bash
# =============================================================================
# network-diag.sh
# SRE network diagnostic runbook — run this during an incident to collect
# a full snapshot: ports, connections, latency, DNS, HTTP reachability.
# Usage: ./network-diag.sh [output-file]
# Example: ./network-diag.sh /tmp/net-diag-$(date +%s).txt
# =============================================================================

set -uo pipefail

OUTPUT="${1:-/tmp/net-diag-$(date +%Y%m%d-%H%M%S).txt}"
TARGETS=("8.8.8.8" "1.1.1.1" "google.com")
HTTP_TARGETS=("https://google.com" "https://github.com")

# ── Helpers ───────────────────────────────────────────────────────────────────
section() {
    echo ""
    echo "════════════════════════════════════════"
    echo "  $1"
    echo "════════════════════════════════════════"
}

run() {
    echo "$ $*"
    eval "$@" 2>&1 || echo "[command failed or not available]"
    echo ""
}

# ── Collect diagnostics ───────────────────────────────────────────────────────
{
echo "SRE Network Diagnostic Report"
echo "Generated: $(date)"
echo "Hostname:  $(hostname)"
echo "User:      $(whoami)"

section "1. Network interfaces"
run "ip addr show"

section "2. Routing table"
run "ip route show"

section "3. Listening ports (with process)"
run "ss -tulnp"

section "4. Active connections (ESTABLISHED)"
run "ss -tnp state established"

section "5. Ping latency"
for target in "${TARGETS[@]}"; do
    echo "--- Ping $target ---"
    ping -c 3 -W 2 "$target" 2>&1 | tail -3
    echo ""
done

section "6. DNS resolution"
for target in "${TARGETS[@]}"; do
    echo "--- dig $target ---"
    dig +short "$target" 2>/dev/null || nslookup "$target" 2>/dev/null || echo "dig/nslookup not available"
    echo ""
done

section "7. HTTP reachability + timing"
for url in "${HTTP_TARGETS[@]}"; do
    echo "--- $url ---"
    curl -o /dev/null -s -w \
        "  status: %{http_code}\n  time_total: %{time_total}s\n  time_connect: %{time_connect}s\n  time_starttransfer: %{time_starttransfer}s\n" \
        --max-time 10 "$url" 2>/dev/null || echo "curl failed"
    echo ""
done

section "8. DNS server in use"
run "cat /etc/resolv.conf"

section "9. Recent network errors (kernel)"
run "dmesg --level=err,warn | grep -i 'net\|eth\|link' | tail -20"

section "10. Open file descriptors (top 5 processes)"
run "lsof -nP 2>/dev/null | awk '{print \$1}' | sort | uniq -c | sort -rn | head -5"

echo ""
echo "════════════════════════════════════════"
echo "  Diagnostic complete"
echo "════════════════════════════════════════"

} | tee "$OUTPUT"

echo ""
echo "Report saved to: $OUTPUT"
