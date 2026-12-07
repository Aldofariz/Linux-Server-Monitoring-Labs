# AGENTS.md: Rules for AI coding agents

You are implementing **Linux Server Monitoring Labs** (`Linux-Server-Monitoring-Labs`: Prometheus, Node Exporter, Grafana, Alertmanager, Docker Compose). Follow these rules.

## Read first
1. [README.md](README.md) for the project overview
2. [ARCHITECTURE.md](ARCHITECTURE.md) for specs and decisions (source of truth)
3. [TASKS.md](TASKS.md) for what to do and in what order

## Workflow
- Work on **one task at a time**, in the order of TASKS.md. Do not start a task before its dependencies are done.
- When finished, tick the checkbox in TASKS.md and give a short summary: files created or changed, how you checked the result, open questions.
- Stay inside the scope of the current task. Do not add features from the Backlog or Future work.
- If a task conflicts with ARCHITECTURE.md, or something is ambiguous, **stop and ask** instead of guessing. The owner uses a consultant who can help resolve it.
- Record every notable decision or deviation in the Decision Log (ARCHITECTURE.md section 10).

## Technical rules
- **Pin image versions.** Never use `latest`. Look up the current stable release of each image when implementing; do not rely on memory. Record the versions in the Decision Log.
- Do not use the obsolete `version:` key in compose files.
- **No secrets in git.** Only `.env.example` is committed, with placeholder values. `.env` is ignored.
- Every variable used in a compose file or template must appear in an `.env.example` with a comment.
- Default to **localhost binding** for Grafana, Prometheus and Alertmanager (`BIND_ADDRESS`). Node Exporter uses host networking (see ARCHITECTURE.md).
- Mount config files read-only. Use named volumes for persistent data.
- **Line endings: LF** for all files, especially shell scripts and templates. Shell scripts must be executable.
- Grafana admin password must be required from `.env` (no default password).
- The stack must start cleanly with empty Telegram variables.
- Do not echo secrets in logs or scripts.
- Prefer simple, readable configuration over clever tricks. Comments explain *why*, not *what*.

## Validation you should run yourself (config checks)
Use temporary containers so nothing needs installing on the host:
- `docker compose config` on every compose file
- `promtool check config` and `promtool check rules` for Prometheus files
- `amtool check-config` for rendered Alertmanager configs (both variants)

Report the result of each check. Functional testing (running scenarios, firing alerts) is done manually by the owner, so do not write test scripts or test documentation unless asked.

## Language
- Code comments, commit messages and documentation are written in **English**.
- Write documentation for beginners: short sentences, exact commands, expected outcome after each important step.

## Do not
- Add Loki, Alloy, Kubernetes, extra exporters, or paid/cloud services.
- Change the repository layout without logging the reason.
- Reformat or rewrite files unrelated to the current task.
- Expose Prometheus, Alertmanager or Node Exporter beyond what ARCHITECTURE.md defines.
