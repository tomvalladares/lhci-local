#!/bin/bash
set -euo pipefail

# ──────────────────────────────────────────────
# Lighthouse CI Collector Entrypoint
# Generates lighthouserc.js dynamically and runs LHCI
#
# All custom env vars use AUDIT_ prefix to avoid
# conflicts with LHCI_* vars reserved by the CLI.
# ──────────────────────────────────────────────

SERVER_URL="${AUDIT_SERVER_URL:?AUDIT_SERVER_URL is required}"
TOKEN="${AUDIT_TOKEN:?AUDIT_TOKEN is required}"
PATHS="${AUDIT_PATHS:-/}"
RUNS="${AUDIT_RUNS:-5}"
TAG="${AUDIT_TAG:-default}"
HASH="${AUDIT_HASH:-$(date +%s)-${TAG}}"
PRESET="${AUDIT_PRESET:-desktop}"
TARGET_URL="${AUDIT_TARGET_URL:-}"
SPA="${AUDIT_SPA:-true}"

# ──────────────────────────────────────────────
# Determine mode: local (staticDistDir) or remote (target URL)
# ──────────────────────────────────────────────
if [ -n "$TARGET_URL" ]; then
    MODE="remote"
    echo "Mode: remote (target: $TARGET_URL)"
else
    MODE="local"
    if [ ! -f /app/dist/index.html ]; then
        echo "ERROR: /app/dist/index.html not found. Mount your dist directory."
        exit 1
    fi
    echo "Mode: local (staticDistDir: /app/dist)"
fi

# ──────────────────────────────────────────────
# Build URL list from PATHS
# ──────────────────────────────────────────────
IFS=',' read -ra PATH_ARRAY <<< "$PATHS"
URL_ENTRIES=""
for p in "${PATH_ARRAY[@]}"; do
    p=$(echo "$p" | xargs) # trim whitespace
    if [ "$MODE" = "remote" ]; then
        base="${TARGET_URL%/}"
        [[ "$p" == /* ]] || p="/$p"
        URL_ENTRIES="${URL_ENTRIES}        \"${base}${p}\",
"
    else
        [[ "$p" == /* ]] || p="/$p"
        URL_ENTRIES="${URL_ENTRIES}        \"${p}\",
"
    fi
done
# Remove trailing comma and newline
URL_ENTRIES=$(echo "$URL_ENTRIES" | sed '$ s/,$//')

# ──────────────────────────────────────────────
# Build Lighthouse settings based on preset
# ──────────────────────────────────────────────
if [ "$PRESET" = "desktop" ]; then
    LIGHTHOUSE_SETTINGS='
            formFactor: "desktop",
            screenEmulation: {
                mobile: false,
                width: 1350,
                height: 940,
                deviceScaleFactor: 1,
                disabled: false,
            },
            throttling: {
                rttMs: 40,
                throughputKbps: 10240,
                cpuSlowdownMultiplier: 1,
                requestLatencyMs: 0,
                downloadThroughputKbps: 0,
                uploadThroughputKbps: 0,
            },
            emulatedUserAgent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36",'
else
    LIGHTHOUSE_SETTINGS='
            formFactor: "mobile",
            throttling: {
                rttMs: 150,
                throughputKbps: 1638.4,
                cpuSlowdownMultiplier: 4,
                requestLatencyMs: 562.5,
                downloadThroughputKbps: 1474.56,
                uploadThroughputKbps: 675,
            },'
fi

# ──────────────────────────────────────────────
# Puppeteer script (optional)
# ──────────────────────────────────────────────
PUPPETEER_CONFIG=""
if [ -f /app/config/puppeteer-script.js ]; then
    PUPPETEER_CONFIG='
            puppeteerScript: "/app/config/puppeteer-script.js",'
    echo "Puppeteer script detected: /app/config/puppeteer-script.js"
fi

# ──────────────────────────────────────────────
# Collect config: local vs remote
# ──────────────────────────────────────────────
if [ "$MODE" = "local" ]; then
    COLLECT_CONFIG="
        staticDistDir: \"/app/dist\",
        isSinglePageApplication: ${SPA},
        url: [
${URL_ENTRIES}
        ],"
else
    COLLECT_CONFIG="
        url: [
${URL_ENTRIES}
        ],"
fi

# ──────────────────────────────────────────────
# Generate lighthouserc.js
# ──────────────────────────────────────────────
cat > /tmp/lighthouserc.js << RCEOF
module.exports = {
    ci: {
        collect: {
            numberOfRuns: ${RUNS},${COLLECT_CONFIG}
            settings: {${LIGHTHOUSE_SETTINGS}${PUPPETEER_CONFIG}
                output: ["html", "json"],
                chromeFlags: "--no-sandbox --disable-gpu --disable-dev-shm-usage",
            },
        },
        upload: {
            target: "lhci",
            serverBaseUrl: "${SERVER_URL}",
            token: "${TOKEN}",
            basicAuth: {},
            ignoreDuplicateBuildFailure: true,
        },
        assert: {
            preset: "lighthouse:recommended",
            assertions: {
                "categories:performance": ["warn", { minScore: 0 }],
                "categories:accessibility": ["warn", { minScore: 0 }],
                "categories:best-practices": ["warn", { minScore: 0 }],
                "categories:seo": ["warn", { minScore: 0 }],
            },
        },
    },
};
RCEOF

echo ""
echo "Generated lighthouserc.js:"
echo "─────────────────────────────"
cat /tmp/lighthouserc.js
echo "─────────────────────────────"
echo ""

# ──────────────────────────────────────────────
# Set build context via environment variables
# These LHCI_BUILD_CONTEXT__* vars are the official
# LHCI way to identify builds in the server.
# ──────────────────────────────────────────────
export LHCI_BUILD_CONTEXT__CURRENT_BRANCH="$TAG"
export LHCI_BUILD_CONTEXT__CURRENT_HASH="$HASH"
export LHCI_BUILD_CONTEXT__COMMIT_TIME=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
export LHCI_BUILD_CONTEXT__COMMIT_MESSAGE="Audit: $TAG"
export LHCI_BUILD_CONTEXT__AUTHOR="lhci-collector"
export LHCI_BUILD_CONTEXT__AVATAR_URL="https://via.placeholder.com/1"
export LHCI_BUILD_CONTEXT__EXTERNAL_BUILD_URL=""

echo "Build context:"
echo "  Branch (tag): $TAG"
echo "  Hash: $HASH"
echo "  Preset: $PRESET"
echo "  Runs: $RUNS"
echo "  Paths: $PATHS"
echo ""

# ──────────────────────────────────────────────
# Run LHCI
# ──────────────────────────────────────────────
echo "Starting Lighthouse CI collect..."
lhci collect --config=/tmp/lighthouserc.js

echo ""
echo "Uploading results..."
lhci upload --config=/tmp/lighthouserc.js

echo ""
echo "Running assertions..."
lhci assert --config=/tmp/lighthouserc.js || true

# ──────────────────────────────────────────────
# Export HTML reports to /app/reports (if mounted)
# ──────────────────────────────────────────────
if [ -d /app/reports ]; then
    echo ""
    echo "Exporting reports..."
    REPORT_DIR="/app/reports/${TAG}-$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$REPORT_DIR"

    # Copy all HTML reports
    cp /app/.lighthouseci/lhr-*.html "$REPORT_DIR/" 2>/dev/null || true

    # Find the median run by performance score and copy as median-run.html
    MEDIAN_HTML=$(node -e "
        const fs = require('fs');
        const path = require('path');
        const dir = '/app/.lighthouseci';
        const jsons = fs.readdirSync(dir).filter(f => f.endsWith('.json') && f.startsWith('lhr-'));
        const runs = jsons.map(f => {
            const lhr = JSON.parse(fs.readFileSync(path.join(dir, f), 'utf8'));
            const html = f.replace('.json', '.html');
            return { score: lhr.categories.performance.score, html };
        }).sort((a, b) => a.score - b.score);
        if (runs.length) console.log(runs[Math.floor(runs.length / 2)].html);
    " 2>/dev/null || echo "")

    if [ -n "$MEDIAN_HTML" ] && [ -f "$REPORT_DIR/$MEDIAN_HTML" ]; then
        cp "$REPORT_DIR/$MEDIAN_HTML" "$REPORT_DIR/median-run.html"
        echo "  Median run: median-run.html"
    fi

    echo "  Reports saved to: $REPORT_DIR/"
fi

echo ""
echo "Audit complete! View results at: ${SERVER_URL}"
