#!/usr/bin/env bash
# web_build.sh - Build script untuk OpenObserve Web dengan support air-gapped deployment
# Usage: ./web_build.sh [--fetch] [--commit] [--offline]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WEB_DIR="${SCRIPT_DIR}"
FETCH_FLAG=false
COMMIT_FLAG=false
OFFLINE_FLAG=false

# Parse arguments
for arg in "$@"; do
    case $arg in
        --fetch) FETCH_FLAG=true ;;
        --commit) COMMIT_FLAG=true ;;
        --offline) OFFLINE_FLAG=true ;;
        *) echo "Unknown argument: $arg"; exit 1 ;;
    esac
done

cd "${WEB_DIR}"

echo "=== OpenObserve Web Build ==="
echo "Directory: ${WEB_DIR}"
echo "Fetch: ${FETCH_FLAG}"
echo "Commit: ${COMMIT_FLAG}"
echo "Offline: ${OFFLINE_FLAG}"
echo ""

# Step 1: Pre-fetch AI datasource content (butuh internet)
if [[ "${FETCH_FLAG}" == "true" ]]; then
    echo "[1/4] Fetching AI datasource content..."
    DS_CONTENT_FORCE=1 node scripts/fetch-datasource-content.mjs
    
    if [[ ! -d "src/assets/ai-datasource-content/generated" ]]; then
        echo "ERROR: Generated folder not created!"
        exit 1
    fi
    
    echo "Generated content:"
    ls -la src/assets/ai-datasource-content/generated/
    cat src/assets/ai-datasource-content/generated/.fetch.json
else
    echo "[1/4] Skipping fetch (use --fetch to enable)"
fi

# Step 2: Commit generated folder (untuk air-gapped deploy)
if [[ "${COMMIT_FLAG}" == "true" ]]; then
    echo "[2/4] Committing generated content..."
    
    # Temporarily remove from .gitignore
    if grep -q "src/assets/ai-datasource-content/generated/" .gitignore; then
        echo "Removing generated/ from .gitignore temporarily..."
        sed -i '/src\/assets\/ai-datasource-content\/generated\//d' .gitignore
        git add .gitignore
    fi
    
    git add src/assets/ai-datasource-content/generated/
    git commit -m "chore: update AI datasource content cache $(date +%F)" || echo "No changes to commit"
    echo "Generated content committed."
else
    echo "[2/4] Skipping commit (use --commit to enable)"
fi

# Step 3: Install dependencies
echo "[3/4] Installing dependencies..."
if [[ "${OFFLINE_FLAG}" == "true" ]]; then
    echo "Offline mode: using npm ci --prefer-offline --no-audit"
    npm ci --prefer-offline --no-audit --legacy-peer-deps
else
    npm install --legacy-peer-deps
fi

# Step 4: Build
echo "[4/4] Building..."
if [[ "${OFFLINE_FLAG}" == "true" ]]; then
    DS_CONTENT_FORCE=0 npm run build
else
    npm run build
fi

echo ""
echo "=== Build Completed Successfully ==="
echo "Output: ${WEB_DIR}/dist"