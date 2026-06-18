#!/bin/bash

# Exit on any error
set -e

echo "🚀 Compiling Go Core Engines..."

# --- 1. Compile for Windows (64-bit DLL) ---
echo "🪟 Building Windows 64-bit DLL..."
GOOS=windows GOARCH=amd64 CGO_ENABLED=1 go build -buildmode=c-shared -o ../windows/clash.dll clashbridge.go

# --- 2. Compile for Android (ARM64 Shared Object) ---
echo "🤖 Building Android ARM64 library..."
# Note: You need the Android NDK installed and path set up in your system environment to run this part
GOOS=android GOARCH=arm64 CGO_ENABLED=1 go build -buildmode=c-shared -o ../android/app/src/main/jniLibs/arm64-v8a/libclash.so clashbridge.go

echo "✅ All native binaries compiled successfully!"