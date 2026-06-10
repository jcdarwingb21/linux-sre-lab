# Linux SRE Lab — Systemd, Observability & Runbooks

![Shell](https://img.shields.io/badge/shell-bash-green)
![Systemd](https://img.shields.io/badge/init-systemd-blue)
![Linux](https://img.shields.io/badge/os-ubuntu%2024.04-orange)
![License](https://img.shields.io/badge/license-MIT-green)

Practical Linux SRE skills demonstrated through real scripts, systemd service configurations, and incident response runbooks. Built as part of an SRE portfolio to show production-level Linux operations knowledge.

---

## Contents

```
linux-sre-lab/
├── scripts/
│   ├── process-monitor.sh    # Process watchdog with auto-restart + rate limiting
│   ├── disk-monitor.sh       # Disk threshold monitor with log compression
│   └── network-diag.sh       # Full network diagnostic snapshot (incident runbook)
├── systemd/
│   ├── app.py                # Sample long-running app with SIGTERM + watchdog
│   ├── myapp.service         # Systemd unit: Restart=on-failure, WatchdogSec, hardening
│   ├── myapp-health.service  # Oneshot health checker triggered by timer
│   └── myapp-health.timer    # Timer: runs health check every 2 minutes
└── docs/
    └── cpu-memory-runbook.md # Incident runbook: high CPU/memory investigation
```

---

## Scripts

### process-monitor.sh

Monitors a named process. If it stops, restarts it automatically. Includes:
- Rate limiting: max N restarts in a time window before giving up
- Structured logging with timestamps and severity levels
- `kill -0` check (no-signal probe — doesn't affect the process)

```bash
chmod +x scripts/process-monitor.sh

# Monitor nginx, restart with systemctl if it dies
./scripts/process-monitor.sh nginx "systemctl start nginx"

# Monitor a custom process
./scripts/process-monitor.sh myapp "/opt/myapp/start.sh"
```

---

### disk-monitor.sh

Monitors disk usage against a configurable threshold. When exceeded:
- Logs top 5 heaviest directories
- Finds log files older than N days
- Compresses them with gzip and moves to archive directory

```bash
chmod +x scripts/disk-monitor.sh

# Default: 80% threshold on /var/log, archive to /var/log/archive
./scripts/disk-monitor.sh

# Custom threshold and paths
./scripts/disk-monitor.sh 75 /var/log /mnt/archive
```

Add to cron for automatic scheduled runs:
```bash
# Run every hour
0 * * * * /opt/sre-lab/scripts/disk-monitor.sh 80 /var/log /var/log/archive
```

---

### network-diag.sh

Collects a full network snapshot — designed to run at the start of a network incident. Captures:
- Interface addresses and routing table
- Listening ports with owning processes (`ss -tulnp`)
- Active established connections
- Ping latency to multiple targets
- DNS resolution checks
- HTTP reachability with timing breakdown (connect, TTFB, total)

```bash
chmod +x scripts/network-diag.sh

# Output to stdout + timestamped file
./scripts/network-diag.sh

# Save to specific file
./scripts/network-diag.sh /tmp/incident-$(date +%s).txt
```

---

## Systemd Setup

Deploy the sample app as a managed systemd service:

```bash
# 1. Copy app to expected location
sudo mkdir -p /opt/myapp
sudo cp systemd/app.py /opt/myapp/app.py
sudo touch /var/log/myapp.log

# 2. Install service units
sudo cp systemd/myapp.service /etc/systemd/system/
sudo cp systemd/myapp-health.service /etc/systemd/system/
sudo cp systemd/myapp-health.timer /etc/systemd/system/

# 3. Reload and enable
sudo systemctl daemon-reload
sudo systemctl enable --now myapp.service
sudo systemctl enable --now myapp-health.timer

# 4. Verify
sudo systemctl status myapp
sudo systemctl list-timers | grep myapp
sudo journalctl -u myapp -f
```

### Test failure recovery

```bash
# Simulate a crash — systemd should restart within 5s
sudo kill -9 $(pgrep -f app.py)

# Watch the restart happen
sudo journalctl -u myapp -f

# Check restart count
sudo systemctl status myapp | grep -E "Main PID|restarts"

# View health check log
tail -f /var/log/myapp-health.log
```

### Key service features

| Directive | Value | Why |
|---|---|---|
| `Restart=on-failure` | on-failure | Restart only on crash, not manual stop |
| `RestartSec=5s` | 5 seconds | Wait before restarting |
| `StartLimitBurst=3` | 3 restarts | Max 3 restarts in 60s window |
| `WatchdogSec=30s` | 30 seconds | Kill and restart if process hangs |
| `NoNewPrivileges=true` | true | Security hardening |
| `PrivateTmp=true` | true | Isolated /tmp |

---

## Runbooks

The `docs/` directory contains incident response runbooks following SRE best practices:

- Structured step-by-step investigation
- Decision trees for common failure modes
- Escalation criteria
- Post-incident checklist (TTD, TTM, root cause, action items)

These runbooks are designed to be followed during a live incident, reducing cognitive load and ensuring consistent response.

---

## Skills demonstrated

- Linux process management (`ps`, `kill`, `strace`, `lsof`, `pgrep`)
- Systemd unit files with production-grade configuration
- Shell scripting with `set -euo pipefail`, structured logging, error handling
- Disk management (`df`, `du`, `find`, `gzip`)
- Network diagnostics (`ss`, `ping`, `dig`, `curl` timing)
- Incident response and runbook writing

---

## Related project

See [sre-portfolio](https://github.com/jcdarwingb21/sre-portfolio) for the CI/CD + Terraform + AWS side of this SRE portfolio.

---

## Author

**Darwin Grueso** — Site Reliability Engineer  
[linkedin.com/in/darwingrueso-656aab201](https://linkedin.com/in/darwingrueso-656aab201)
