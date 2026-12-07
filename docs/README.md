# Infrastructure Monitoring Lab

A ready-to-run monitoring stack for Linux servers built with **Prometheus**, **Node Exporter**, **Grafana**, and **Alertmanager** (Telegram notifications), all via Docker Compose. Everything is free and open source.

> **Status:** work in progress. Sections marked `TODO(T9)` are completed in the final task (see [TASKS.md](TASKS.md)). The finished README must be complete enough for a beginner to use the project without reading any other file.

## Features

- One-command **demo mode** on a single machine (laptop, Linux / macOS / Windows via Docker Desktop or WSL).
- **Multi-node mode**: one monitoring server plus any number of Linux VMs running only Node Exporter.
- Add or remove monitored servers by editing a single file (`file_sd`), with no Prometheus restart.
- Grafana datasource and the *Node Exporter Full* dashboard provisioned automatically (as code).
- Alerting out of the box: instance down, high CPU, high memory, disk almost full.
- Optional Telegram notifications. The stack works normally without a token.
- Pinned image versions for reproducible setups.

## Repository structure

```
infra-monitoring-lab/
├── server/        # Prometheus, Grafana, Alertmanager
├── agent/         # Node Exporter only (installed on each target VM)
├── demo/          # Single-machine mode
├── .env.example
├── README.md
├── AGENTS.md      # Rules for AI coding agents
├── ARCHITECTURE.md
└── TASKS.md
```

The exact tree is defined in [ARCHITECTURE.md](ARCHITECTURE.md).

## Documentation map

| File | Audience | Purpose |
|---|---|---|
| README.md | Users | How to run and use the project |
| ARCHITECTURE.md | AI agent / contributors | Design, decisions, exact specs |
| TASKS.md | AI agent | Ordered work items |
| AGENTS.md | AI agent | Working rules and conventions |

## Prerequisites

TODO(T9): Docker Engine / Docker Desktop, Docker Compose v2 (minimum version required by the compose files), Git, a Telegram account (optional).

## Quick start: demo mode

TODO(T9): exact commands, URLs and default ports, how to log in to Grafana, where the dashboard is.

## Multi-node mode

TODO(T9): step-by-step for the monitoring server and for each target VM, how to register a target in `targets/nodes.yml`.

## Configuration reference (`.env`)

TODO(T9): table of every variable: name, default, required or optional, description.

## Telegram alerts (optional)

TODO(T9): create bot via @BotFather, get chat ID, fill `.env`, restart Alertmanager, what happens without a token.

## Adding and removing monitored servers

TODO(T9): `targets/nodes.yml` format with labels (`name`, `environment`, `role`) and an example.

## Alert rules

TODO(T9): table of the four rules (condition, duration, severity) and how to tune thresholds.

## Security

TODO(T9): localhost binding, ufw rules for port 9100 (and why Docker-published ports bypass ufw, so Node Exporter uses host networking), Tailscale for cross-internet VMs, Grafana password policy. Never expose Prometheus, Alertmanager or Node Exporter to the public internet.

## Platform notes

TODO(T9): on Docker Desktop (Windows/macOS) demo mode shows metrics of Docker's internal Linux VM, not the host OS. Use native Linux or multi-node mode for accurate host metrics. WSL notes: keep the repo inside the WSL filesystem and use LF line endings.

## Troubleshooting

TODO(T9): target shows DOWN, no data in Grafana, Telegram not received, port already in use, permission errors on volumes, CRLF errors in scripts.

## Roadmap

- Loki + Grafana Alloy for logging
- Basic auth / TLS for Node Exporter
- `predict_linear` disk-full prediction alert

## License

TODO(T9): MIT unless the owner decides otherwise.
