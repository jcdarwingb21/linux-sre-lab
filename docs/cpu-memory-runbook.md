# Incident Response Runbook — High CPU / Memory

**Severity:** P1/P2  
**Last updated:** 2026-06-10  
**Owner:** SRE Team

---

## When to use this runbook

- CPU consistently above 90% for more than 5 minutes
- Memory usage above 85% with no expected batch job running
- System response time degraded, alerts firing in Grafana/Prometheus

---

## Step 1 — Identify the offending process

```bash
# Top CPU consumers
ps aux --sort=-%cpu | head -10

# Top memory consumers
ps aux --sort=-%mem | head -10

# Live view with CPU and memory
top -b -n 1 | head -20

# Per-process I/O
iotop -b -n 1 -o | head -10
```

**What to look for:**
- A process consuming >50% CPU unexpectedly
- A process in state `D` (uninterruptible sleep — likely I/O blocked)
- A zombie process (`Z` state) accumulating

---

## Step 2 — Inspect the process

```bash
PID=<offending-pid>

# What syscalls is it making?
strace -p $PID -c -f &
sleep 10
kill %1

# What files/sockets does it have open?
lsof -p $PID

# What's its memory map?
cat /proc/$PID/maps | head -20

# How much CPU/memory over time?
pidstat -p $PID 1 5
```

---

## Step 3 — Check system resources

```bash
# Memory breakdown
free -h
cat /proc/meminfo | grep -E "MemFree|Cached|SwapUsed"

# Disk I/O
iostat -xz 1 3

# Load average and CPU breakdown
vmstat 1 5

# Filesystem usage
df -hT
```

---

## Step 4 — Decision tree

```
High CPU?
├── Known process (web server, DB) → Check for traffic spike or slow queries
├── Unknown process → strace + lsof → escalate if suspicious
└── Kernel thread → Check dmesg for hardware errors

High Memory?
├── Single process → Check for memory leak → restart if safe
├── Many processes → Check for fork bomb → ulimit -u
└── OOM killer active? → dmesg | grep -i "oom"
```

---

## Step 5 — Mitigation

```bash
# Reduce priority before killing (gives process time to clean up)
renice +19 -p $PID

# Send SIGTERM first (graceful)
kill -15 $PID
sleep 5

# Only if process doesn't respond to SIGTERM
kill -9 $PID

# Restart via systemd (preferred — handles dependencies)
systemctl restart <service-name>
```

---

## Step 6 — Post-incident

```bash
# Check systemd logs for crash reason
journalctl -u <service-name> --since "1 hour ago"

# Check kernel logs
dmesg --level=err,warn | tail -30

# Document in postmortem:
# - What triggered the alert
# - Time to detection (TTD)
# - Time to mitigation (TTM)
# - Root cause
# - Action items to prevent recurrence
```

---

## Escalation

| Condition | Action |
|---|---|
| Process won't die with kill -9 | State `D` — reboot required |
| OOM killer active | Scale up memory or reduce replicas |
| Recurring within 24h | Open P1 ticket, page on-call lead |
| Suspected security incident | Isolate host, page security team |

---

## Related runbooks

- [High disk usage](./disk-runbook.md)
- [Network connectivity issues](./network-runbook.md)
- [Service restart procedure](./service-restart.md)
