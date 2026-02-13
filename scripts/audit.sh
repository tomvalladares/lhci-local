#!/bin/bash
set -euo pipefail

# ──────────────────────────────────────────────
# LHCI Audit: run Lighthouse CI audits
#
# Usage:
#   audit.sh --dist ./dist [options]
#   audit.sh --target https://myapp.com [options]
#
# Options:
#   --dist DIR        Path to built static files (local mode)
#   --target URL      Remote URL to audit (remote mode)
#   --paths P1,P2     Comma-separated paths to audit (default: /)
#   --runs N          Number of runs per URL (default: 5)
#   --tag NAME        Tag for this audit (default: current git branch)
#   --preset P        desktop or mobile (default: desktop)
#   --no-spa          Disable SPA mode for local builds
# ──────────────────────────────────────────────

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LIGHTHOUSE_DIR="$(dirname "$SCRIPT_DIR")"

# Load .env if exists
if [ -f "$LIGHTHOUSE_DIR/.env" ]; then
    set -a
    source "$LIGHTHOUSE_DIR/.env"
    set +a
fi

# Defaults
DIST_DIR=""
TARGET=""
PATHS="/"
RUNS="5"
TAG=""
PRESET="desktop"
SPA="true"

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --dist)
            DIST_DIR="$2"
            shift 2
            ;;
        --target)
            TARGET="$2"
            shift 2
            ;;
        --paths)
            PATHS="$2"
            shift 2
            ;;
        --runs)
            RUNS="$2"
            shift 2
            ;;
        --tag)
            TAG="$2"
            shift 2
            ;;
        --preset)
            PRESET="$2"
            shift 2
            ;;
        --no-spa)
            SPA="false"
            shift
            ;;
        -h|--help)
            echo "Usage:"
            echo "  audit.sh --dist ./dist [--paths /,/about] [--runs 5] [--tag name] [--preset desktop|mobile] [--no-spa]"
            echo "  audit.sh --target https://myapp.com [--paths /,/about] [--runs 5] [--tag name] [--preset desktop|mobile]"
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            exit 1
            ;;
    esac
done

# Validate mode
if [ -n "$DIST_DIR" ] && [ -n "$TARGET" ]; then
    echo "ERROR: --dist and --target are mutually exclusive."
    exit 1
fi

if [ -z "$DIST_DIR" ] && [ -z "$TARGET" ]; then
    echo "ERROR: Specify either --dist DIR or --target URL."
    echo "Run with --help for usage."
    exit 1
fi

# Validate dist directory
if [ -n "$DIST_DIR" ]; then
    DIST_DIR=$(cd "$DIST_DIR" 2>/dev/null && pwd)
    if [ ! -f "$DIST_DIR/index.html" ]; then
        echo "ERROR: $DIST_DIR/index.html not found."
        echo "Run 'npm run build' first."
        exit 1
    fi
fi

# Default tag: git branch of the project being audited, or "manual"
if [ -z "$TAG" ]; then
    if [ -n "$DIST_DIR" ]; then
        TAG=$(git -C "$DIST_DIR/.." rev-parse --abbrev-ref HEAD 2>/dev/null || echo "manual")
    else
        TAG="manual"
    fi
fi

# Check token
if [ -z "${LHCI_TOKEN:-}" ]; then
    echo "ERROR: LHCI_TOKEN not set. Run setup.sh first."
    exit 1
fi

# Generate unique hash for this run
HASH="$(date +%s)-${TAG}"

# Ensure server is running
"$SCRIPT_DIR/server.sh" start

LHCI_SERVER_PORT="${LHCI_SERVER_PORT:-9001}"
SERVER_URL="http://localhost:${LHCI_SERVER_PORT}"

echo ""
echo "──────────────────────────────────────"
echo "  LHCI Audit"
echo "──────────────────────────────────────"
if [ -n "$DIST_DIR" ]; then
    echo "  Mode:    local"
    echo "  Dist:    $DIST_DIR"
else
    echo "  Mode:    remote"
    echo "  Target:  $TARGET"
fi
echo "  Paths:   $PATHS"
echo "  Runs:    $RUNS"
echo "  Tag:     $TAG"
echo "  Preset:  $PRESET"
echo "  SPA:     $SPA"
echo "──────────────────────────────────────"
echo ""

# Ensure reports directory exists
REPORTS_DIR="$LIGHTHOUSE_DIR/reports"
mkdir -p "$REPORTS_DIR"

COMMON_ARGS=(
    -e "AUDIT_TOKEN=${LHCI_TOKEN}"
    -e "AUDIT_PATHS=${PATHS}"
    -e "AUDIT_RUNS=${RUNS}"
    -e "AUDIT_TAG=${TAG}"
    -e "AUDIT_HASH=${HASH}"
    -e "AUDIT_PRESET=${PRESET}"
    -e "AUDIT_SPA=${SPA}"
    -v "${REPORTS_DIR}:/app/reports"
)

if [ -n "$DIST_DIR" ]; then
    docker compose -f "$LIGHTHOUSE_DIR/docker-compose.yml" run --rm \
        "${COMMON_ARGS[@]}" \
        -e "AUDIT_TARGET_URL=" \
        -v "${DIST_DIR}:/app/dist:ro" \
        collector
else
    docker compose -f "$LIGHTHOUSE_DIR/docker-compose.yml" run --rm \
        "${COMMON_ARGS[@]}" \
        -e "AUDIT_TARGET_URL=${TARGET}" \
        collector
fi

# Find and open the median-run report
LATEST_REPORT_DIR=$(ls -td "$REPORTS_DIR"/${TAG}-* 2>/dev/null | head -1)
if [ -n "$LATEST_REPORT_DIR" ] && [ -f "$LATEST_REPORT_DIR/median-run.html" ]; then
    REPORT_PATH="$LATEST_REPORT_DIR/median-run.html"
    echo ""
    echo "──────────────────────────────────────"
    echo "  Opening median-run Lighthouse report"
    echo "  $REPORT_PATH"
    echo "──────────────────────────────────────"
    if command -v open > /dev/null 2>&1; then
        open "$REPORT_PATH"
    elif command -v xdg-open > /dev/null 2>&1; then
        xdg-open "$REPORT_PATH"
    fi
else
    echo ""
    echo "Audit complete! View results at: ${SERVER_URL}"
fi

echo ""
echo "All reports: $LATEST_REPORT_DIR/"
echo "Dashboard:   ${SERVER_URL}"
