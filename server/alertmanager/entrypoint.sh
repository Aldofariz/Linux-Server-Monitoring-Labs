#!/bin/sh
set -eu

TEMPLATE_DIR="/etc/alertmanager/templates"
CONFIG_OUT="/tmp/alertmanager.yml"
TOKEN_FILE="/tmp/telegram_bot_token"

token="${TELEGRAM_BOT_TOKEN:-}"
chat_id="${TELEGRAM_CHAT_ID:-}"

if [ -n "$token" ] && [ -n "$chat_id" ]; then
  # Ensure chat_id is a valid integer (may be negative for Telegram groups)
  case "$chat_id" in
    -[0-9]*|[0-9]*)
      stripped="${chat_id#-}"
      case "$stripped" in
        ""|*[!0-9]*)
          echo "ERROR: TELEGRAM_CHAT_ID must be an integer." >&2
          exit 1
          ;;
      esac
      ;;
    *)
      echo "ERROR: TELEGRAM_CHAT_ID must be an integer." >&2
      exit 1
      ;;
  esac

  # Write token with restrictive permissions; never echo it to stdout/stderr
  (umask 077 && printf '%s' "$token" > "$TOKEN_FILE")

  # Official prom/alertmanager image has no envsubst; use sed after validating integer chat_id
  sed "s|\${TELEGRAM_CHAT_ID}|${chat_id}|g" \
    "${TEMPLATE_DIR}/alertmanager.telegram.yml.tmpl" > "$CONFIG_OUT"
  echo "Alertmanager: Telegram receiver enabled."
else
  if [ -n "$token" ] || [ -n "$chat_id" ]; then
    echo "Alertmanager: both TELEGRAM_BOT_TOKEN and TELEGRAM_CHAT_ID are required; falling back to null receiver." >&2
  else
    echo "Alertmanager: Telegram not configured; using null receiver."
  fi
  cp "${TEMPLATE_DIR}/alertmanager.null.yml.tmpl" "$CONFIG_OUT"
fi

# Support validation-only dry runs if RENDER_ONLY=1 is set
if [ "${RENDER_ONLY:-0}" = "1" ]; then
  exit 0
fi

exec /bin/alertmanager --config.file="$CONFIG_OUT" "$@"
