#!/bin/bash
# Build script for the orbital frontend.
#
# Builds:
# 1. WASM package via wasm-pack
# 2. Elm app via elm make
# 3. Copies artifacts into frontend/static/ for serving

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
WASM_DIR="$ROOT_DIR/crates/orbital-wasm"
FRONTEND_DIR="$SCRIPT_DIR"
STATIC_DIR="$FRONTEND_DIR/static"

echo "==> Building WASM..."
cd "$WASM_DIR"
wasm-pack build --target web

echo "==> Copying WASM artifacts..."
mkdir -p "$STATIC_DIR/pkg"
cp "$WASM_DIR/pkg/orbital_wasm.js" "$STATIC_DIR/pkg/"
cp "$WASM_DIR/pkg/orbital_wasm_bg.wasm" "$STATIC_DIR/pkg/"

echo "==> Building Elm..."
cd "$FRONTEND_DIR"
elm make src/Main.elm --output="$STATIC_DIR/elm.js" --optimize

echo "==> Done!"
echo "    Serve frontend/static/ with any HTTP server:"
echo "    cd $STATIC_DIR && python3 -m http.server 8080"
