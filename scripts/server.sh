#!/bin/bash
set -euo pipefail

# ──────────────────────────────────────────────
# LHCI Server Management
# Usage: server.sh [start|stop|status|logs|restart|url]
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

wait_for_healthy() {
    local timeout=${1:-30}
    local elapsed=0
    echo "Waiting for LHCI server to be healthy..."
    while [ $elapsed -lt $timeout ]; do
        if curl -sf "${SERVER_URL}/healthz" > /dev/null 2>&1; then
            echo "LHCI server is healthy."
            return 0
        fi
        sleep 1
        elapsed=$((elapsed + 1))
    done
    echo "ERROR: LHCI server did not become healthy within ${timeout}s."
    return 1
}

is_running() {
    docker compose -f "$LIGHTHOUSE_DIR/docker-compose.yml" ps --status running server 2>/dev/null | grep -q server
}

case "${1:-status}" in
    start)
        if is_running; then
            echo "LHCI server is already running at ${SERVER_URL}"
            exit 0
        fi
        echo "Starting LHCI server..."
        docker compose -f "$LIGHTHOUSE_DIR/docker-compose.yml" up -d server
        wait_for_healthy 30
        echo "LHCI server is running at ${SERVER_URL}"
        ;;

    stop)
        echo "Stopping LHCI server..."
        docker compose -f "$LIGHTHOUSE_DIR/docker-compose.yml" down
        echo "LHCI server stopped."
        ;;

    status)
        if is_running && curl -sf "${SERVER_URL}/healthz" > /dev/null 2>&1; then
            echo "LHCI server is running at ${SERVER_URL}"
        else
            echo "LHCI server is not running."
            exit 1
        fi
        ;;

    logs)
        docker compose -f "$LIGHTHOUSE_DIR/docker-compose.yml" logs -f server
        ;;

    restart)
        echo "Restarting LHCI server..."
        docker compose -f "$LIGHTHOUSE_DIR/docker-compose.yml" restart server
        wait_for_healthy 30
        echo "LHCI server is running at ${SERVER_URL}"
        ;;

    url)
        echo "${SERVER_URL}"
        ;;

    *)
        echo "Usage: server.sh [start|stop|status|logs|restart|url]"
        exit 1
        ;;
esac
