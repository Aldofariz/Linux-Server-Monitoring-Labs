# Linux Server Monitoring Labs

A ready-to-run monitoring stack for Linux servers built with **Prometheus**, **Node Exporter**, **Grafana**, and **Alertmanager** (with optional Telegram notifications), packaged with Docker Compose. Everything is free and open source.

## Table of contents

- [Overview and architecture](#overview-and-architecture)
- [Features](#features)
- [Repository structure](#repository-structure)
- [Prerequisites](#prerequisites)
- [Quick start: demo mode](#quick-start-demo-mode)
- [Multi-node mode](#multi-node-mode)
- [Configuration reference (.env)](#configuration-reference-env)
- [Telegram alerts (optional)](#telegram-alerts-optional)
- [Adding and removing monitored servers](#adding-and-removing-monitored-servers)
- [Alert rules](#alert-rules)
- [Security](#security)
- [Platform notes](#platform-notes)
- [Upgrading](#upgrading)
- [Troubleshooting](#troubleshooting)
- [Roadmap](#roadmap)
- [License](#license)

## Overview and architecture

This stack collects Linux host metrics (CPU, memory, disk, network, system load), stores them in Prometheus, visualizes them in a pre-configured Grafana dashboard, and sends alerts through Alertmanager.

```mermaid
flowchart LR
  NE["Node Exporter (:9100)<br/>Target Linux host(s)"] <-- "Scrape metrics (15s)" --> PROM["Prometheus (:9090)<br/>TSDB + Alert rules"]
  PROM -- "Firing alerts" --> AM["Alertmanager (:9093)<br/>Routing + Inhibit"]
  AM -- "Optional" --> TG["Telegram Bot"]
  GRAF["Grafana (:3000)<br/>Node Exporter Full"] -- "PromQL queries" --> PROM
```

Two deployment modes are supported from the same repository:

1. **Demo mode (`demo/`)**: Runs Prometheus, Grafana, Alertmanager, and Node Exporter together on a single machine (laptop, Linux, macOS, or Windows via Docker Desktop/WSL).
2. **Multi-node mode (`server/` + `agent/`)**: Runs Prometheus, Grafana, and Alertmanager on one monitoring server (`server/`), and runs only Node Exporter (`agent/`) on each Linux VM you want to monitor.

## Features

- One-command **demo mode** on a single machine without duplicating server config files.
- **Multi-node mode**: one monitoring server plus any number of Linux VMs running only Node Exporter.
- Add or remove monitored servers by editing a single file (`server/targets/nodes.yml`), reloaded automatically every 30 seconds with no Prometheus restart.
- Grafana datasource and the *Node Exporter Full* dashboard (ID `1860`, revision `46`) provisioned automatically as code.
- Four built-in alert rules: instance down, high CPU, high memory, and disk almost full.
- Optional Telegram notifications; the stack starts cleanly with a null receiver when Telegram variables are empty.
- Pinned image versions (`prom/prometheus:v3.16.0`, `prom/node-exporter:v1.13.1`, `prom/alertmanager:v0.35.1`, `grafana/grafana:13.3.2`) for reproducible deployments.

## Repository structure

```text
Linux-Server-Monitoring-Labs/
├── .env.example                 # Root environment template (used by demo mode)
├── .gitignore                   # Ignores .env and local data
├── .gitattributes               # Enforces LF line endings for scripts/configs
├── README.md                    # Project Instructions
├── docs/                        # Project documentation
│   ├── ARCHITECTURE.md
│   ├── TASKS.md
│   └── AGENTS.md
├── server/                      # Monitoring server stack (Prometheus, Grafana, Alertmanager)
│   ├── docker-compose.yml
│   ├── .env.example
│   ├── prometheus/
│   │   ├── prometheus.yml
│   │   └── rules/node-alerts.yml
│   ├── targets/nodes.yml        # Target VMs list for multi-node mode
│   ├── alertmanager/
│   │   ├── alertmanager.telegram.yml.tmpl
│   │   ├── alertmanager.null.yml.tmpl
│   │   └── entrypoint.sh
│   └── grafana/
│       ├── provisioning/
│       └── dashboards/node-exporter-full.json
├── agent/                       # Target VM stack (Node Exporter only)
│   ├── docker-compose.yml
│   └── .env.example
└── demo/                        # Single-machine demo mode (reuses server/ configs)
    ├── docker-compose.yml
    └── targets/nodes.yml
```

## Prerequisites

- **Docker Engine** (Linux) or **Docker Desktop** (Windows / macOS)
- **Docker Compose v2.24.0 or newer** (required for `!override` in `demo/docker-compose.yml`; `server/` and `agent/` work on any Docker Compose v2 release)
- **Git**
- **Telegram account** (optional, only if you want alert notifications on Telegram)

Check your Docker and Compose versions before starting:

```bash
docker --version
docker compose version
```

Expected outcome: Docker reports its version and `docker compose version` reports `v2.24.0` or higher.

## Quick start: demo mode

Use demo mode to test the entire monitoring stack on one machine.

1. **Clone the repository and enter the folder:**

   ```bash
   git clone <your-repo-url> Linux-Server-Monitoring-Labs
   cd Linux-Server-Monitoring-Labs
   ```

2. **Create your `.env` file from the template:**

   ```bash
   cp .env.example .env
   ```

   On Windows PowerShell:

   ```powershell
   Copy-Item .env.example .env
   ```

3. **Set a Grafana admin password:**

   Open `.env` in a text editor and set a strong password for `GRAFANA_ADMIN_PASSWORD` (the stack will refuse to start if this is empty). Leave `TELEGRAM_BOT_TOKEN` and `TELEGRAM_CHAT_ID` empty for now if you do not need Telegram alerts yet.

4. **Start the demo stack from the repository root:**

   ```bash
   docker compose --env-file .env -f demo/docker-compose.yml up -d
   ```

   Expected outcome: Docker pulls the pinned images and starts `alertmanager`, `prometheus`, `grafana`, and `node-exporter`.

5. **Verify all containers are running and healthy:**

   ```bash
   docker compose --env-file .env -f demo/docker-compose.yml ps
   ```

   Expected outcome: All four services show status `Up` (with `(healthy)` on `alertmanager`, `prometheus`, and `grafana`).

6. **Open the web UIs (localhost only by default):**
   - **Grafana:** [http://127.0.0.1:3000](http://127.0.0.1:3000)
   - **Prometheus:** [http://127.0.0.1:9090](http://127.0.0.1:9090)
   - **Alertmanager:** [http://127.0.0.1:9093](http://127.0.0.1:9093)

7. **View the provisioned dashboard in Grafana:**
   - Open [http://127.0.0.1:3000](http://127.0.0.1:3000) and log in with `GRAFANA_ADMIN_USER` (default: `admin`) and your `GRAFANA_ADMIN_PASSWORD`.
   - Go to **Dashboards** in the left menu and open **Node Exporter Full**.
   - Within ~15–30 seconds, CPU, memory, disk, and network panels display metrics for `demo-host`.

8. **Stop the demo stack:**
   - Stop containers while keeping stored metrics and Grafana settings:

     ```bash
     docker compose --env-file .env -f demo/docker-compose.yml down
     ```

   - Stop containers **and delete all stored data** (named volumes):

     ```bash
     docker compose --env-file .env -f demo/docker-compose.yml down -v
     ```

## Multi-node mode

Use multi-node mode when you have a dedicated **monitoring server** and one or more **target Linux VMs**.

### Step 1: Start the monitoring server

On your monitoring server:

1. Clone the repository and go to the `server/` directory:

   ```bash
   git clone <your-repo-url> Linux-Server-Monitoring-Labs
   cd Linux-Server-Monitoring-Labs/server
   ```

2. Create `server/.env` and set `GRAFANA_ADMIN_PASSWORD`:

   ```bash
   cp .env.example .env
   ```

   Edit `.env`:
   - Set a strong `GRAFANA_ADMIN_PASSWORD`.
   - Keep `BIND_ADDRESS=127.0.0.1` if you will access Grafana via an SSH tunnel (most secure).
   - If you need to open Grafana directly from your laptop over a private LAN or Tailscale, set `BIND_ADDRESS` to the monitoring server's private/Tailscale IP (or `0.0.0.0` only behind a strict firewall; see [Security](#security)).

3. Start Prometheus, Alertmanager, and Grafana:

   ```bash
   docker compose up -d
   ```

   Expected outcome: `docker compose ps` shows `alertmanager`, `prometheus`, and `grafana` as `Up (healthy)`.

4. Find the monitoring server's private/LAN/Tailscale IP (needed for firewall rules on target VMs):

   ```bash
   hostname -I
   ```

   If using Tailscale, run `tailscale ip -4`.

### Step 2: Start the Node Exporter agent on each target VM

On each Linux VM you want to monitor:

1. Clone the repository and go to the `agent/` directory:

   ```bash
   git clone <your-repo-url> Linux-Server-Monitoring-Labs
   cd Linux-Server-Monitoring-Labs/agent
   ```

2. Create `agent/.env`:

   ```bash
   cp .env.example .env
   ```

   By default, Node Exporter listens on `0.0.0.0:9100`. To bind only to a specific interface (for example, a Tailscale IP), set `NODE_EXPORTER_BIND` in `agent/.env`.

3. Allow port `9100` **only** from your monitoring server's IP (see [Security](#security) for details):

   ```bash
   sudo ufw allow from <MONITORING_SERVER_IP> to any port 9100 proto tcp
   ```

4. Start Node Exporter:

   ```bash
   docker compose up -d
   ```

5. Confirm Node Exporter is serving metrics locally on the target VM:

   ```bash
   curl -s http://127.0.0.1:9100/metrics | head -n 5
   ```

   Expected outcome: Lines starting with `# HELP` and `# TYPE` appear.

### Step 3: Register the target VM on the monitoring server

1. On the monitoring server, edit `server/targets/nodes.yml` and add your target VM's IP and port `9100` (see [Adding and removing monitored servers](#adding-and-removing-monitored-servers) for the exact format).
2. Wait up to 30 seconds for Prometheus to reload `nodes.yml` automatically (no container restart required).
3. Open Prometheus Targets at `http://<MONITORING_SERVER>:9090/targets` (via SSH tunnel or your configured `BIND_ADDRESS`).
   - Expected outcome: Your target appears under the `node` job with **State = UP**.
4. Open Grafana (`http://<MONITORING_SERVER>:3000`), navigate to **Dashboards -> Node Exporter Full**, and pick your server from the **Nodename** / **Instance** dropdown.

### Opening Grafana from your laptop

- **Recommended (keeps `BIND_ADDRESS=127.0.0.1`):** Create an SSH local port forward from your laptop:

  ```bash
  ssh -L 3000:127.0.0.1:3000 -L 9090:127.0.0.1:9090 <user>@<MONITORING_SERVER_IP>
  ```

  Then open [http://127.0.0.1:3000](http://127.0.0.1:3000) in your laptop's browser.
- **Alternative (host-only / LAN / Tailscale IP):** Set `BIND_ADDRESS=<SERVER_PRIVATE_OR_TAILSCALE_IP>` in `server/.env` and run `docker compose up -d`. Setting `BIND_ADDRESS=0.0.0.0` exposes Grafana (`3000`), Prometheus (`9090`), and Alertmanager (`9093`) on **all** network interfaces, so only do this if a firewall blocks public access to ports `9090` and `9093`.

## Configuration reference (.env)

| Variable | Default | Required | Scope | Purpose |
|---|---|---|---|---|
| `BIND_ADDRESS` | `127.0.0.1` | No | Server / Demo | Host IP to bind Grafana (`3000`), Prometheus (`9090`), and Alertmanager (`9093`) |
| `GRAFANA_ADMIN_USER` | `admin` | No | Server / Demo | Grafana administrator username |
| `GRAFANA_ADMIN_PASSWORD` | *(none)* | **Yes** | Server / Demo | Grafana administrator password; compose fails if unset or empty |
| `PROMETHEUS_RETENTION` | `15d` | No | Server / Demo | How long Prometheus retains time-series metrics data |
| `TELEGRAM_BOT_TOKEN` | *(empty)* | No | Server / Demo | Telegram bot token from `@BotFather`; enables Telegram alerts when paired with `TELEGRAM_CHAT_ID` |
| `TELEGRAM_CHAT_ID` | *(empty)* | No | Server / Demo | Numeric Telegram user or group chat ID (groups usually start with `-100...`) |
| `NODE_EXPORTER_BIND` | `0.0.0.0` | No | Agent | IP address Node Exporter binds to on the target VM |
| `NODE_EXPORTER_PORT` | `9100` | No | Agent | TCP port Node Exporter listens on |

## Telegram alerts (optional)

When `TELEGRAM_BOT_TOKEN` or `TELEGRAM_CHAT_ID` is empty, Alertmanager automatically loads `alertmanager.null.yml.tmpl` (a no-op `"null"` receiver). The stack starts and runs normally without sending external messages.

To enable Telegram notifications:

1. **Create a bot:**
   - Message `@BotFather` on Telegram and send `/newbot`.
   - Follow the prompts to pick a name and username.
   - Copy the **HTTP API token** `@BotFather` gives you.

2. **Find your `TELEGRAM_CHAT_ID`:**
   - **Personal chat:** Send a message to your new bot, then visit `https://api.telegram.org/bot<YOUR_BOT_TOKEN>/getUpdates` in a browser (or `curl`) and look for `"chat":{"id":123456789}`.
   - **Group chat:** Add your bot to the group, send a message in the group (e.g., `/start` or mention the bot), and check `getUpdates` again. Group IDs are negative integers (for example, `-1001234567890`).

3. **Update `.env`:**

   ```dotenv
   TELEGRAM_BOT_TOKEN=123456789:ABCDefghIJKlmnoPQRstuvWXYZ
   TELEGRAM_CHAT_ID=-1001234567890
   ```

4. **Recreate Alertmanager so it picks up the new environment variables:**
   - For **demo mode** (from repo root):

     ```bash
     docker compose --env-file .env -f demo/docker-compose.yml up -d alertmanager
     ```

   - For **multi-node server** (inside `server/`):

     ```bash
     docker compose up -d alertmanager
     ```

5. **Confirm Telegram mode is active (no secret is printed in logs):**

   ```bash
   docker compose logs alertmanager
   ```

   Expected outcome: Logs include `Alertmanager: Telegram receiver enabled.`

## Adding and removing monitored servers

In multi-node mode, targets are stored in `server/targets/nodes.yml`. Prometheus watches this file via `file_sd_configs` and reloads changes every 30 seconds with **no restart**.

Each entry accepts one or more `targets` and descriptive `labels` (`name`, `environment`, `role`):

```yaml
- targets: ["192.168.56.102:9100"]
  labels:
    name: app-server-1
    environment: production
    role: web

- targets:
    - "192.168.56.103:9100"
    - "192.168.56.104:9100"
  labels:
    name: db-cluster
    environment: production
    role: database
```

- **To add a server:** Append a target block and save `server/targets/nodes.yml`.
- **To remove a server:** Delete or comment out its block and save `server/targets/nodes.yml`.

## Alert rules

Alert rules live in `server/prometheus/rules/node-alerts.yml`:

| Alert | Condition | `for` | Severity |
|---|---|---|---|
| `InstanceDown` | `up{job="node"} == 0` | `2m` | `critical` |
| `HighCPU` | Average non-idle CPU usage `> 85%` (5m rate) | `10m` | `warning` |
| `HighMemory` | Memory usage `(1 - MemAvailable / MemTotal) * 100 > 90%` | `10m` | `warning` |
| `DiskAlmostFull` | Writable host filesystem usage `> 85%` (excludes pseudo/Docker/container mounts) | `10m` | `warning` |

Alertmanager also includes an inhibit rule: when a `critical` alert (such as `InstanceDown`) is firing for an instance, `warning` alerts for that same `instance` are suppressed.

### Tuning thresholds and reloading Prometheus

1. Open `server/prometheus/rules/node-alerts.yml`. Each alert has a comment explaining how to adjust its threshold (for example, changing `> 85` to `> 90` or changing `for: 10m`).
2. Validate the syntax (optional, uses a temporary container):

   ```bash
   docker run --rm --entrypoint promtool \
     -v "$(pwd)/server/prometheus/rules:/etc/prometheus/rules:ro" \
     prom/prometheus:v3.16.0 check rules /etc/prometheus/rules/node-alerts.yml
   ```

3. Reload Prometheus without downtime (works because `--web.enable-lifecycle` is enabled):

   ```bash
   curl -X POST http://127.0.0.1:9090/-/reload
   ```

   (Replace `127.0.0.1` if you changed `BIND_ADDRESS`.)

## Security

- **Localhost binding by default:** Grafana (`3000`), Prometheus (`9090`), and Alertmanager (`9093`) bind to `127.0.0.1` by default (`BIND_ADDRESS=127.0.0.1`). **Never** expose Prometheus, Alertmanager, or Node Exporter to the public internet (Prometheus has no built-in authentication and `--web.enable-lifecycle` is enabled; Node Exporter exposes host process and filesystem metadata).
- **Why Node Exporter uses host networking and how to firewall port 9100:** Docker's standard bridge port publishing (`ports:`) inserts NAT rules that **bypass `ufw`**. Because `agent/docker-compose.yml` uses `network_mode: host`, standard `ufw` rules work as expected. Always restrict port `9100` to only your monitoring server:

  ```bash
  sudo ufw allow from <MONITORING_SERVER_IP> to any port 9100 proto tcp
  sudo ufw reload
  ```

- **Cross-internet VMs (Tailscale):** If your monitoring server and target VMs are across different networks or cloud providers, install **Tailscale** on all nodes instead of opening port `9100` publicly. Set `NODE_EXPORTER_BIND=<TARGET_TAILSCALE_IP>` in `agent/.env` and use the target's Tailscale IP in `server/targets/nodes.yml`.
- **Grafana password policy:** `GRAFANA_ADMIN_PASSWORD` is mandatory with no default, and both user sign-up (`GF_USERS_ALLOW_SIGN_UP=false`) and anonymous access (`GF_AUTH_ANONYMOUS_ENABLED=false`) are disabled.
- **Secrets management:** `.env` files are git-ignored. Never commit `.env` or paste your `TELEGRAM_BOT_TOKEN` into config files or logs. Alertmanager's `entrypoint.sh` stores the token in a private runtime file (`/tmp/telegram_bot_token` with `umask 077`) rather than writing it into the rendered YAML config.

## Platform notes

- **Docker Desktop (Windows / macOS):** In demo mode, containers run inside Docker Desktop's internal Linux VM, so Node Exporter metrics reflect **Docker's Linux VM**, not your Windows or macOS host hardware. For real host metrics, use native Linux or multi-node mode targeting Linux VMs.
- **Windows + WSL2:** Keep the cloned repository inside your WSL2 Linux filesystem (for example `~/projects/Linux-Server-Monitoring-Labs`), **not** under `/mnt/c/...`, for better file-watching/mount performance and consistent Linux permissions. `.gitattributes` enforces LF line endings for scripts, YAML, templates, and JSON files. Note that WSL2 exposes Windows drives and driver paths (such as `/usr/lib/wsl/drivers`) as `9p` mounts, which `DiskAlmostFull` excludes by default to avoid false alerts from Windows disk usage.

## Upgrading

All persistent data lives in Docker named volumes (`prometheus_data`, `alertmanager_data`, `grafana_data`), separate from containers.

1. Update the pinned image tag in `server/docker-compose.yml` (and `agent/docker-compose.yml` / `demo/docker-compose.yml` for Node Exporter).
2. Pull the new image and recreate containers:
   - **Demo mode:**

     ```bash
     docker compose --env-file .env -f demo/docker-compose.yml pull
     docker compose --env-file .env -f demo/docker-compose.yml up -d
     ```

   - **Multi-node server (inside `server/`):**

     ```bash
     docker compose pull
     docker compose up -d
     ```

   - **Target VM agent (inside `agent/`):**

     ```bash
     docker compose pull
     docker compose up -d
     ```

Your Prometheus metrics, Alertmanager silences, and Grafana settings remain preserved in the named volumes.

## Troubleshooting

- **Target shows `DOWN` in Prometheus:**
  - Check that Node Exporter is running on the target (`docker compose ps` in `agent/`).
  - Test connectivity from the monitoring server: `curl -I http://<TARGET_IP>:9100/metrics`.
  - Check `ufw status` on the target VM to confirm port `9100` allows the monitoring server's IP.
  - Check `server/targets/nodes.yml` for typos in IP/port or YAML indentation.
- **No data in Grafana:**
  - Verify Prometheus has `UP` targets at `http://127.0.0.1:9090/targets`.
  - Check that Grafana's Prometheus datasource is healthy (**Connections -> Data sources -> Prometheus -> Save & test**).
  - Ensure your time range in the top-right corner of Grafana is set to **Last 15 minutes** or **Last 1 hour** and your system clock is accurate.
- **Telegram notifications not received:**
  - Run `docker compose logs alertmanager` and verify it says `Alertmanager: Telegram receiver enabled.` (if it says `null receiver`, ensure both `TELEGRAM_BOT_TOKEN` and `TELEGRAM_CHAT_ID` are set in `.env` and recreate Alertmanager with `docker compose up -d alertmanager`).
  - Confirm `TELEGRAM_CHAT_ID` is a valid integer (group IDs are negative, e.g. `-100...`).
  - Ensure you sent at least one message to the bot (or added it to the group) before testing, and check if an alert is actually firing (beyond its `for:` duration) in `http://127.0.0.1:9090/alerts` and `http://127.0.0.1:9093`.
- **Port already in use (`3000`, `9090`, `9093`, or `9100`):**
  - Find what is using the port (`ss -tulpn | grep 3000` on Linux, or `netstat -ano | findstr 3000` on Windows) and stop the conflicting process, or change `NODE_EXPORTER_PORT` in `agent/.env` for Node Exporter.
- **Volume permission errors:**
  - Named volumes (`prometheus_data`, `alertmanager_data`, `grafana_data`) handle container UIDs (`nobody` / `472`) automatically. If you switched from host bind-mounts or see permission denied errors, inspect container logs (`docker compose logs <service>`) and avoid manually creating host directories owned by `root` for data storage.
- **False `DiskAlmostFull` alert on WSL2 / Docker Desktop (e.g., `/usr/lib/wsl/drivers`):**
  - WSL2 mounts Windows host drives/paths using the `9p` filesystem, so they may appear in Node Exporter disk panels alongside Linux filesystems. `DiskAlmostFull` in `server/prometheus/rules/node-alerts.yml` excludes `fstype=~"9p"` so Windows drive usage does not trigger false alerts.
- **CRLF errors in `entrypoint.sh` (e.g., `/bin/sh^M: bad interpreter`):**
  - Convert line endings to LF (`dos2unix server/alertmanager/entrypoint.sh`) or re-checkout with Git respecting `.gitattributes` (`git checkout -- server/alertmanager/entrypoint.sh`), and ensure `entrypoint.sh` has executable permissions (`chmod +x server/alertmanager/entrypoint.sh`).

## Roadmap

- Centralized logging with Loki + Grafana Alloy
- Basic auth / TLS for Node Exporter endpoints
- Predictive disk-full alert using `predict_linear`
- Additional infrastructure dashboards
