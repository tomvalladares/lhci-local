#!/bin/bash
set -euo pipefail

# ──────────────────────────────────────────────
# Open LHCI Server Dashboard
# ──────────────────────────────────────────────

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LIGHTHOUSE_DIR="$(dirname "$SCRIPT_DIR")"

# Load .env if exists
if [ -f "$LIGHTHOUSE_DIR/.env" ]; then
    set -a
    source "$LIGHTHOUSE_DIR/.env"
    set +a
fi

LHCI_SERVER_PORT="${LHCI_SERVER_PORT:-9001}"
SERVER_URL="http://localhost:${LHCI_SERVER_PORT}"

# Check server is running
if ! curl -sf "${SERVER_URL}/healthz" > /dev/null 2>&1; then
    echo "LHCI server is not running. Starting..."
    "$SCRIPT_DIR/server.sh" start
fi

echo "──────────────────────────────────────"
echo "  LHCI Dashboard"
echo "──────────────────────────────────────"
echo ""
echo "  Opening: ${SERVER_URL}"
echo ""
echo "  Comparison rules:"
echo "  - Compare local-before vs local-after (dev feedback)"
echo "  - Compare prod-before vs prod-after (deploy validation)"
echo "  - NEVER compare local vs production directly"
echo ""
echo "  Filter by 'branch' in the UI to compare tags."
echo "──────────────────────────────────────"

# Open browser (macOS / Linux)
if command -v open > /dev/null 2>&1; then
    open "$SERVER_URL"
elif command -v xdg-open > /dev/null 2>&1; then
    xdg-open "$SERVER_URL"
else
    echo "Open ${SERVER_URL} in your browser."
fi
