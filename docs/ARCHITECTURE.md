# ARCHITECTURE

This document is the source of truth for design decisions and specifications. If a task conflicts with this file, stop and ask the owner (see AGENTS.md).

## 1. Goals and scope

**Goal:** production-usable infrastructure monitoring stack for Linux servers, runnable on a laptop or across several VMs.

**In scope (v1):** Prometheus, Node Exporter, Grafana (provisioned), Alertmanager with Telegram, two deployment modes.

**Out of scope (v1):** Loki/Alloy, Kubernetes, application exporters, node exporter basic auth/TLS, Grafana Cloud or any paid service, HA/clustering.

## 2. Components

| Component | Role | Notes |
|---|---|---|
| Prometheus | Scrapes metrics, evaluates alert rules | `file_sd` for targets, retention configurable |
| Node Exporter | Exposes Linux host metrics on `:9100` | Runs on every monitored host |
| Grafana OSS | Dashboards | Datasource + dashboard provisioned from files |
| Alertmanager | Routes alerts to Telegram | Config rendered from template at start |

Data flow: `Node Exporter <-(scrape, pull)- Prometheus -(alerts)-> Alertmanager -> Telegram`, and `Grafana -(query)-> Prometheus`.

## 3. Deployment modes

### 3.1 Multi-node mode
- **Monitoring server** runs `server/docker-compose.yml` (Prometheus, Grafana, Alertmanager).
- **Each target VM** runs `agent/docker-compose.yml` (Node Exporter only).
- Targets are listed in `server/targets/nodes.yml`.

### 3.2 Demo mode (single machine)
- Started with a single command from the repo root: `docker compose --env-file .env -f demo/docker-compose.yml up -d`.
- Reuses `server/docker-compose.yml` via `extends` and `volumes: !override` on `prometheus` (to swap `server/targets` for `demo/targets`) with zero duplicated config files. Requires Docker Compose `>= v2.24.0`.
- Node Exporter in demo mode **cannot** use `network_mode: host` reliably on Docker Desktop. Run it as a normal service on the compose network (with `pid: host`, `/` mounted read-only at `/host`, `--path.rootfs=/host`) and scrape it as `node-exporter:9100`. Use a demo-specific targets file (`demo/targets/nodes.yml`) that points to it.
- Demo mode must work on Linux, Docker Desktop (Windows via WSL, macOS).

## 4. Repository layout (target)

```
Linux-Server-Monitoring-Labs/
├── .env.example
├── .gitignore                  # ignores .env, local data
├── .gitattributes              # *.sh, *.yml, *.yaml, *.tmpl, *.json, *.md text eol=lf
├── docs/
│   ├── README.md
│   ├── ARCHITECTURE.md
│   ├── TASKS.md
│   └── AGENTS.md
├── server/
│   ├── docker-compose.yml
│   ├── .env.example
│   ├── prometheus/
│   │   ├── prometheus.yml
│   │   └── rules/node-alerts.yml
│   ├── targets/nodes.yml
│   ├── alertmanager/
│   │   ├── alertmanager.telegram.yml.tmpl
│   │   ├── alertmanager.null.yml.tmpl
│   │   └── entrypoint.sh
│   └── grafana/
│       ├── provisioning/
│       │   ├── datasources/prometheus.yml
│       │   └── dashboards/dashboards.yml
│       └── dashboards/node-exporter-full.json
├── agent/
│   ├── docker-compose.yml
│   └── .env.example
└── demo/
    ├── docker-compose.yml
    └── targets/nodes.yml
```

Adjust only if a technical reason requires it, and record the reason in the Decision Log (section 10).

## 5. Configuration specs

### 5.1 Prometheus
- `scrape_interval: 15s`, `evaluation_interval: 15s`.
- Retention via flag `--storage.tsdb.retention.time=${PROMETHEUS_RETENTION:-15d}`.
- `--web.enable-lifecycle` enabled (port is bound to localhost by default).
- Scrape jobs:
  - `prometheus` (self)
  - `alertmanager`
  - `node`: `file_sd_configs` with `files: [/etc/prometheus/targets/*.yml]`, `refresh_interval: 30s`
- `rule_files: /etc/prometheus/rules/*.yml`; `alerting` points to `alertmanager:9093`.
- Persistent named volume for `/prometheus`.

### 5.2 Targets file (`nodes.yml`)
```yaml
- targets: ["192.168.56.102:9100"]
  labels:
    name: vm-target-1
    environment: lab
    role: general
```
Each entry may list several targets. Labels `name`, `environment`, `role` are expected. Shipped file contains one commented example (multi-node) and, for demo, one working entry.

### 5.3 Node Exporter (agent)
- Image pinned. `network_mode: host`, `pid: host`, `restart: unless-stopped`.
- Mount `/` as `/host:ro,rslave`; command includes `--path.rootfs=/host`.
- Listen address configurable: `--web.listen-address=${NODE_EXPORTER_BIND:-0.0.0.0}:${NODE_EXPORTER_PORT:-9100}`.
- No `ports:` section (not valid with host networking).
- README must explain: restrict port 9100 with ufw or bind to a Tailscale IP.

### 5.4 Alert rules (`rules/node-alerts.yml`)

| Alert | Expression (reference) | `for` | Severity |
|---|---|---|---|
| InstanceDown | `up{job="node"} == 0` | 2m | critical |
| HighCPU | `100 - avg by (instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100 > 85` | 10m | warning |
| HighMemory | `(1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes) * 100 > 90` | 10m | warning |
| DiskAlmostFull | `(1 - node_filesystem_avail_bytes{fstype!~"tmpfs\|overlay\|squashfs\|ramfs\|devtmpfs"} / node_filesystem_size_bytes{fstype!~"tmpfs\|overlay\|squashfs\|ramfs\|devtmpfs"}) * 100 > 85` | 10m | warning |

- Expressions above are references; the agent must validate them with `promtool check rules` and may refine them (for example excluding duplicate mountpoints produced by the `/host` mount).
- Every alert has `summary` and `description` annotations that include `{{ $labels.instance }}`, the current value, and the `name` label when present.
- Thresholds should be easy to find and change; document how in README.

### 5.5 Alertmanager
- Routing: `group_by: [alertname, instance]`, `group_wait: 30s`, `group_interval: 5m`, `repeat_interval: 4h`, `send_resolved: true`.
- Optional inhibit rule: a `critical` alert suppresses `warning` alerts of the same `instance`.
- **Two templates**, chosen at container start by `entrypoint.sh`:
  - If both `TELEGRAM_BOT_TOKEN` and `TELEGRAM_CHAT_ID` are non-empty, render `alertmanager.telegram.yml.tmpl`.
  - Otherwise render `alertmanager.null.yml.tmpl` (a receiver with no integrations), so Alertmanager starts cleanly.
- Rendering uses `envsubst` (or equivalent) so the user only edits `.env`. Verify that the chosen mechanism works with the pinned image (the official image is minimal and may lack `envsubst`; a small init/entrypoint approach is acceptable). `chat_id` must render as an integer. If the pinned Alertmanager supports `bot_token_file`, prefer it over writing the token into the rendered config.
- Never print the token in logs.
- Persistent volume for Alertmanager data (silences).

### 5.6 Grafana
- Admin credentials required from `.env`: use `${GRAFANA_ADMIN_PASSWORD:?GRAFANA_ADMIN_PASSWORD is required}` style so compose fails clearly if unset. No default password.
- Sign-up and anonymous access disabled.
- Datasource provisioned with a **fixed `uid`** (for example `prometheus`), URL `http://prometheus:9090`, default.
- Dashboard provider loads `/var/lib/grafana/dashboards`. The dashboard is *Node Exporter Full* (grafana.com ID 1860) stored as JSON in the repo. Provisioning cannot import by ID, so the JSON must be downloaded, committed, and its datasource placeholder (such as `${DS_PROMETHEUS}`) replaced with the fixed uid so it works without manual steps. Note the dashboard revision used and its source URL in a comment file or the Decision Log.
- Persistent named volume for `/var/lib/grafana`.

### 5.7 Ports and binding

| Service | Port | Default bind |
|---|---|---|
| Grafana | 3000 | `${BIND_ADDRESS:-127.0.0.1}` |
| Prometheus | 9090 | `${BIND_ADDRESS:-127.0.0.1}` |
| Alertmanager | 9093 | `${BIND_ADDRESS:-127.0.0.1}` |
| Node Exporter | 9100 | `${NODE_EXPORTER_BIND:-0.0.0.0}` (restrict via firewall/VPN) |

For multi-node use where the user opens Grafana from another machine (for example a VM reached from the laptop), the README must explain setting `BIND_ADDRESS` to the VM's host-only IP or `0.0.0.0`, together with the security implications.

### 5.8 Environment variables (`.env.example`)

| Variable | Default | Required | Purpose |
|---|---|---|---|
| `GRAFANA_ADMIN_USER` | `admin` | no | Grafana admin user |
| `GRAFANA_ADMIN_PASSWORD` | none | **yes** | Grafana admin password |
| `PROMETHEUS_RETENTION` | `15d` | no | Data retention |
| `BIND_ADDRESS` | `127.0.0.1` | no | Bind address for server UIs |
| `TELEGRAM_BOT_TOKEN` | empty | no | Enables Telegram alerts |
| `TELEGRAM_CHAT_ID` | empty | no | Telegram chat/group ID |
| `NODE_EXPORTER_BIND` | `0.0.0.0` | no | Agent listen address |
| `NODE_EXPORTER_PORT` | `9100` | no | Agent port |

Image versions are pinned in compose files (or in `.env` variables with pinned defaults); never `latest`. Look up the latest stable release of each image at implementation time instead of relying on memory, and record the versions in the Decision Log.

## 6. Security requirements

- `.env` is git-ignored; only `.env.example` is committed, containing no real secrets.
- Server UIs bind to localhost by default.
- Node Exporter uses host networking so ufw rules apply (ports published by Docker bypass ufw).
- Recommended networks documented in README: same LAN with ufw allow-list of the monitoring server IP on 9100; cross-internet via Tailscale.
- Basic auth/TLS for Node Exporter is out of scope for v1.

## 7. Platform notes

- Docker Desktop (Windows/macOS): demo mode exposes metrics of Docker's Linux VM, not the host. Documented in README.
- WSL: keep the repo in the Linux filesystem, not `/mnt/c`. `.gitattributes` enforces LF for scripts and templates.

## 8. Conventions

- Compose file format: no obsolete `version:` key. Minimum Docker Compose version: **v2.24.0** (required for `volumes: !override` in `demo/docker-compose.yml`; `server/` and `agent/` work with Docker Compose v2+).
- Named volumes for persistent data. `restart: unless-stopped` for services.
- Healthchecks where cheap (Prometheus `/-/ready`, Grafana `/api/health`, Alertmanager `/-/ready`), and `depends_on` conditions where useful.
- YAML 2-space indent. Comments explain *why*, in English.
- Bring-up must need only: copy `.env.example` to `.env`, fill required values, run compose.

## 9. Future work (not in v1)

Loki + Grafana Alloy (Promtail is deprecated), Node Exporter basic auth/TLS, `predict_linear` disk alert, more dashboards.

## 10. Decision Log

| Date | Decision | Reason |
|---|---|---|
| (initial) | Scope = Prometheus + Node Exporter + Grafana + Alertmanager (Telegram); Loki deferred | Alerting matters more than logging for real use; keeps scope manageable for a beginner |
| (initial) | Two deployment modes from one repo | Easy trial on a laptop plus real multi-VM use |
| (initial) | `file_sd` for targets | Add servers without restarting Prometheus |
| (initial) | Telegram as the notification channel | Free and simple |
| (initial) | Tailscale recommended for cross-internet VMs | Avoids exposing ports; simpler than manual WireGuard |
| 2026-12-07 | Keep `README.md`, `AGENTS.md`, `ARCHITECTURE.md`, and `TASKS.md` under `docs/` | Owner preference to keep the repository root clean |
| 2026-12-07 | Omit `LICENSE` file in v1 scaffold | Owner instructed not to write a license file yet |
| 2026-12-07 | Pin Prometheus image to `prom/prometheus:v3.16.0` | Latest stable Prometheus release at implementation time |
| 2026-12-07 | Pin Node Exporter image to `prom/node-exporter:v1.13.1` | Latest stable Node Exporter release at implementation time |
| 2026-12-07 | Refine `HighCPU` (`avg without (cpu, mode)`) and `DiskAlmostFull` (exclude `nsfs\|autofs`, `/var/lib/docker/.*`, `/host(/.*)?`, and `size > 0` guard) | Preserve `name` label in `HighCPU` annotations and avoid container/rootfs duplicate mountpoint noise |
| 2026-12-07 | Pin Alertmanager image to `prom/alertmanager:v0.35.1` | Latest stable Alertmanager release at implementation time |
| 2026-12-07 | Render Alertmanager config in `entrypoint.sh` via `sed` + `bot_token_file` | Official `prom/alertmanager:v0.35.1` image has no `envsubst`; `bot_token_file` keeps the bot token out of rendered YAML |
| 2026-12-07 | Pin Grafana image to `grafana/grafana:13.3.2` | Latest stable Grafana OSS release at implementation time |
| 2026-12-07 | Use *Node Exporter Full* ID `1860` revision `46` (`https://grafana.com/grafana/dashboards/1860`, downloaded from `https://grafana.com/api/dashboards/1860/revisions/46/download`), replacing `${ds_prometheus}` with fixed `uid: prometheus` | Ensures zero-touch dashboard provisioning without manual import |
| 2026-12-07 | Reuse `server/docker-compose.yml` in `demo/docker-compose.yml` via `extends` + `volumes: !override` (single `-f` command: `docker compose --env-file .env -f demo/docker-compose.yml up -d`), requiring Docker Compose `>= v2.24.0` | Keeps one `-f` command, resolves `server/` relative mounts automatically, swaps only `targets/` to `demo/targets`, and isolates demo volumes/network under the `demo` project |
| 2026-12-07 | Add `9p` to excluded `fstype` regex in both numerator and denominator of `DiskAlmostFull` | In WSL2/Docker Desktop, `9p` mounts (e.g., `/usr/lib/wsl/drivers`) expose Windows drive usage and trigger false disk alerts |

The agent appends new entries here (pinned versions, dashboard revision, demo mechanism, any deviation).
