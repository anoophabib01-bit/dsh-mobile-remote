#!/usr/bin/env bash
# dsh-mobile-remote — macOS / Linux setup
# =========================================
# One-shot wizard: install Tailscale, enable `tailscale serve`, capture the
# ts.net URL, and set DSH_TAILNET_HOST so the plugin's patch wires the host
# into dsh's /api trust fence.
#
# Usage:
#   bash ./scripts/setup.sh
#   bash ./scripts/setup.sh --port 3080
#
# Requires: an existing DeepSeek Harness web install (see README for the
# dsh-mobile-remote bundle install).

set -euo pipefail

PORT="${PORT:-3080}"

step() { printf '\n==> %s\n' "$1"; }
ok()   { printf '  OK: %s\n' "$1"; }
warn() { printf '  !  %s\n' "$1" >&2; }

# ── Step 0: preflight ──────────────────────────────────────────────────────
step "Preflight"
if ! command -v tailscale >/dev/null 2>&1; then
    warn "tailscale CLI not found on PATH."
    if [[ "${SKIP_INSTALL:-0}" != "1" ]]; then
        warn "Install Tailscale first: https://tailscale.com/download"
        warn "macOS: brew install --cask tailscale   |   Linux: use your package manager"
    fi
    exit 1
fi
ok "tailscale CLI found"

# ── Step 1: signed in? ─────────────────────────────────────────────────────
step "Check Tailscale sign-in"
if ! tailscale whois >/dev/null 2>&1; then
    warn "Not signed in. Run: tailscale login (then re-run this script)."
    tailscale login
    exit 1
fi
ok "Signed in"

# ── Step 2: publish the port ───────────────────────────────────────────────
step "Publish port ${PORT} into the tailnet"
SERVE_OUT="$(tailscale serve --bg "${PORT}" 2>&1 || true)"
SERVE_TEXT="$(printf '%s\n' "$SERVE_OUT")"

if printf '%s' "$SERVE_TEXT" | grep -q "Serve is not enabled"; then
    printf '\nTailscale "Serve" is not enabled for this account yet.\n'
    printf 'Open this link, click Enable, then re-run this script:\n\n  https://login.tailscale.com/f/serve\n'
    exit 1
fi

URL="$(printf '%s\n' "$SERVE_TEXT" | grep -oE 'https://[a-z0-9.-]+\.ts\.net/??' | head -n1 || true)"
if [[ -z "$URL" ]]; then
    warn "Could not parse a ts.net URL from 'tailscale serve' output:"
    printf '%s\n' "$SERVE_TEXT"
    read -rp "Paste the ts.net URL tailscale serve printed (e.g. https://jin.xxx.ts.net/): " URL
fi
ok "Serving at: ${URL}"

# ── Step 3: set DSH_TAILNET_HOST ───────────────────────────────────────────
step "Persist DSH_TAILNET_HOST"
HOSTNAME="$(printf '%s' "$URL" | sed -E 's#^https?://##; s#/.*$##')"   # jin.xxx.ts.net
DSH_HOME="${DSH_HOME:-$HOME/.dsh}"
ENV_FILE="${DSH_HOME}/.env"
mkdir -p "${DSH_HOME}"
touch "${ENV_FILE}"
if grep -q "^DSH_TAILNET_HOST=" "${ENV_FILE}"; then
    sed -i.bak -E "s#^DSH_TAILNET_HOST=.*#DSH_TAILNET_HOST=${HOSTNAME}#" "${ENV_FILE}"
else
    printf 'DSH_TAILNET_HOST=%s\n' "${HOSTNAME}" >> "${ENV_FILE}"
fi
ok "Wrote DSH_TAILNET_HOST=${HOSTNAME} to ${ENV_FILE}"

# ── Step 4: summary ────────────────────────────────────────────────────────
step "Done"
cat <<EOF

  Mobile URL : ${URL}
  Tailnet host: ${HOSTNAME} (written to DSH_TAILNET_HOST)

  Next steps:
    1. Install Tailscale on your phone and sign in with the SAME account.
    2. Restart your DeepSeek Harness (the composition loads at boot).
    3. Open ${URL} on your phone.

  If the page loads but the API returns HTTP 403, verify ${HOSTNAME} is in
  ${ENV_FILE} and that you restarted dsh (see docs/troubleshooting.md).

  Security: keep this URL private and DO NOT enable Tailscale 'funnel'.
  trustedHosts is a DNS-rebinding fence, not authentication.
EOF
