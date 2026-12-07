# TASKS

Work through tasks **in order**. Read [ARCHITECTURE.md](ARCHITECTURE.md) and [AGENTS.md](AGENTS.md) first. Update the checkbox and the status line of a task when you finish it. Do not start a task before its dependencies are done.

Status legend: `[ ]` todo, `[~]` in progress, `[x]` done.

---

## T0: Repository scaffold
- [x] **Depends on:** none

**Do**
- Create the folder structure from ARCHITECTURE.md section 4 (empty placeholders are fine).
- Create `.gitignore` (ignore `.env`, local data, editor files), `.gitattributes` (LF for `*.sh`, `*.yml`, `*.yaml`, `*.tmpl`, `*.json`), and `LICENSE` (MIT).
- Create root `.env.example` with all variables from ARCHITECTURE.md section 5.8, each with a comment.

**Done when**
- Structure matches the architecture; `.env.example` lists every variable with its default and a short explanation; no real secrets anywhere.

---

## T1: Prometheus and targets
- [x] **Depends on:** T0

**Do**
- Write `server/prometheus/prometheus.yml` per section 5.1 (jobs `prometheus`, `alertmanager`, `node` with `file_sd`).
- Write `server/targets/nodes.yml` with a commented example in the format of section 5.2.
- Start `server/docker-compose.yml` with the Prometheus service: pinned image, retention flag, lifecycle flag, config/rules/targets mounts (read-only), named volume, healthcheck, localhost binding via `BIND_ADDRESS`.

**Done when**
- `promtool check config` passes (run in a temporary container).
- Compose file has no `latest` tags and no obsolete `version:` key.

---

## T2: Node Exporter agent
- [ ] **Depends on:** T0

**Do**
- Write `agent/docker-compose.yml` per section 5.3 (host network, host pid, `/` mounted at `/host:ro,rslave`, rootfs flag, configurable listen address and port).
- Write `agent/.env.example`.
- Add short comments in the compose file on why host networking is used (ufw behavior).

**Done when**
- Compose config is valid (`docker compose config`), image pinned, no `ports:` section, variables documented in `agent/.env.example`.

---

## T3: Alert rules
- [ ] **Depends on:** T1

**Do**
- Write `server/prometheus/rules/node-alerts.yml` with the four alerts in section 5.4, including `severity` labels and `summary`/`description` annotations.
- Review the expressions for correctness with the `/host` rootfs mount (avoid duplicate or irrelevant filesystems) and adjust if needed.
- Add a comment above each alert explaining the threshold and how to tune it.

**Done when**
- `promtool check rules` passes. Any change from the reference expressions is noted in the Decision Log.

---

## T4: Alertmanager and Telegram
- [ ] **Depends on:** T1, T3

**Do**
- Create `alertmanager.telegram.yml.tmpl`, `alertmanager.null.yml.tmpl`, and `entrypoint.sh` per section 5.5.
- Add the Alertmanager service to `server/docker-compose.yml`: pinned image, healthcheck, named volume, localhost binding, env passthrough for Telegram variables.
- Ensure the stack starts cleanly when the Telegram variables are empty.
- Verify the template mechanism works with the pinned image. If `envsubst` is unavailable in the image, implement a clean alternative (init container or minimal entrypoint) and record it in the Decision Log.
- Make sure the token is never echoed to logs and that `chat_id` renders as an integer.

**Done when**
- `amtool check-config` passes on **both** rendered variants (with and without Telegram values).
- `entrypoint.sh` uses LF line endings and is executable (git mode 755).

---

## T5: Grafana provisioning and dashboard
- [ ] **Depends on:** T1

**Do**
- Add the Grafana service to `server/docker-compose.yml` per section 5.6 (required admin password with a clear error, no sign-up, no anonymous access, named volume, healthcheck, localhost binding).
- Write datasource provisioning with a fixed `uid`.
- Write dashboard provider provisioning.
- Download *Node Exporter Full* (grafana.com ID 1860) as JSON, commit it as `server/grafana/dashboards/node-exporter-full.json`, and replace the datasource placeholder with the fixed uid so no manual import is needed. Record the revision and source URL in the Decision Log.

**Done when**
- Provisioning files are valid YAML/JSON, the dashboard JSON references the provisioned datasource uid, and the compose service mounts everything read-only.

---

## T6: Complete server compose
- [ ] **Depends on:** T1, T3, T4, T5

**Do**
- Review `server/docker-compose.yml` as a whole: service ordering and `depends_on` with healthchecks, shared network, volumes, consistent variable names with `.env.example`.
- Create `server/.env.example` consistent with the root one.

**Done when**
- `docker compose config` succeeds with a sample `.env`; every variable used in compose files appears in an `.env.example`.

---

## T7: Demo mode
- [ ] **Depends on:** T2, T6

**Do**
- Implement `demo/docker-compose.yml` per section 3.2: reuse `server/` files (no duplicated configs), add a bridge-network Node Exporter service, and use `demo/targets/nodes.yml` pointing to `node-exporter:9100`.
- Ensure the single documented command brings up the entire stack and that `.env` handling is straightforward from the repo root.
- Record the chosen reuse mechanism (`include` vs multiple `-f`) in the Decision Log and state the minimum Docker Compose version needed.

**Done when**
- `docker compose config` for demo is valid and resolves all paths correctly; no config file from `server/` is duplicated in `demo/`.

---

## T8: Repo polish
- [ ] **Depends on:** T7

**Do**
- Re-check every file against AGENTS.md conventions (no `latest`, LF endings, comments, no secrets).
- Make sure all variables and ports in ARCHITECTURE.md match the implemented files; fix the document if the implementation intentionally differs (and log it).
- Optional: a minimal `Makefile` with `up`, `down`, `logs` shortcuts, only if it adds clarity.

**Done when**
- No inconsistencies between ARCHITECTURE.md, the compose files and the `.env.example` files.

---

## T9 (final): Complete README.md
- [ ] **Depends on:** T8

The README is the main deliverable for end users. Complete **every** `TODO(T9)` section in the existing README.md. It must let a beginner who has only Docker installed run each mode successfully, using the real commands, paths, ports and variable names of the implemented project.

**Required content**
1. **Overview and architecture**: short explanation plus a simple diagram (Mermaid or ASCII) of the data flow and the two modes.
2. **Prerequisites**: Docker/Compose versions, supported OS, Git; Telegram optional.
3. **Quick start, demo mode**: clone, copy `.env`, which values to set (required Grafana password), start command, URLs for Grafana/Prometheus/Alertmanager, login, where to find the dashboard, how to stop and how to remove data.
4. **Multi-node mode**: separate steps for the monitoring server and for each target VM, how to find the server IP, how to add the target in `nodes.yml`, how to confirm the target is UP (Prometheus Targets page), and how to open Grafana from another machine (`BIND_ADDRESS` and its implications).
5. **Configuration reference**: a table of every `.env` variable (default, required/optional, purpose).
6. **Telegram alerts**: create a bot with @BotFather, obtain the chat ID (including for groups), fill `.env`, restart the affected service, and what happens when left empty.
7. **Add/remove servers**: `nodes.yml` format and labels, with examples; note that no restart is needed.
8. **Alert rules**: table of the four alerts, and how to change thresholds and reload Prometheus.
9. **Security**: localhost default, ufw example allowing only the monitoring server on 9100, why host networking matters for ufw, Tailscale option for cross-internet VMs, strong Grafana password, never expose Prometheus/Alertmanager/Node Exporter publicly.
10. **Platform notes**: Docker Desktop limitation for demo mode; WSL tips (repo in Linux filesystem, LF endings).
11. **Upgrading**: how to change pinned image versions and re-deploy; data persistence in named volumes.
12. **Troubleshooting**: at least target DOWN, no data in Grafana, no Telegram message, port in use, volume permission errors, CRLF errors.
13. **Roadmap and License** sections finalized.

**Done when**
- No `TODO(T9)` markers remain; every command in the README matches the files in the repo; every `.env` variable is documented; the document is organized with a table of contents.

---

## Backlog (do NOT start unless the owner asks)
- Loki + Grafana Alloy
- Node Exporter basic auth / TLS
- `predict_linear` disk-full alert
- Additional dashboards
