#!/bin/bash
# Apply OwpenGram patches to Telegram-iOS
# Usage: ./apply-patches.sh /path/to/Telegram-iOS

set -e

TELEGRAM_IOS_PATH="${1:-./Telegram-iOS}"
PATCHES_DIR="$(dirname "$0")"

if [ ! -d "$TELEGRAM_IOS_PATH" ]; then
    echo "Error: Telegram-iOS not found at $TELEGRAM_IOS_PATH"
    echo "Usage: $0 /path/to/Telegram-iOS"
    exit 1
fi

echo "Applying OwpenGram patches to $TELEGRAM_IOS_PATH"

cd "$TELEGRAM_IOS_PATH"

# 1. Create OwpenGram module directory
mkdir -p Telegram/OwpenGram

# 2. Copy Swift files
echo "Copying OwpenGram Swift files..."
cp "$PATCHES_DIR"/02-OwpenGramServer.swift Telegram/OwpenGram/
cp "$PATCHES_DIR"/03-OwpenGramServers.swift Telegram/OwpenGram/
cp "$PATCHES_DIR"/04-ServerSelectViewController.swift Telegram/OwpenGram/
cp "$PATCHES_DIR"/05-AddServerViewController.swift Telegram/OwpenGram/
cp "$PATCHES_DIR"/06-MTProtoIntegration.swift Telegram/OwpenGram/

# 3. Update configuration
echo "Updating build configuration..."
cat > build-system/owpengram-configuration.json <<'EOF'
{
    "bundle_id": "org.owpengram.OwpenGram",
    "api_id": "YOUR_API_ID",
    "api_hash": "YOUR_API_HASH",
    "team_id": "YOUR_TEAM_ID",
    "is_internal_build": "false",
    "is_appstore_build": "true",
    "appstore_id": "0",
    "app_specific_url_scheme": "owpengram",
    "premium_iap_product_id": "",
    "enable_siri": false,
    "enable_icloud": false
}
EOF

# 4. Create module map for OwpenGram
cat > Telegram/OwpenGram/OwpenGram.modulemap <<'EOF'
module OwpenGram [system] {
    header "OwpenGram.h"
    export *
    module * { export * }
}
EOF

# 5. Create bridging header if needed
cat > Telegram/OwpenGram/OwpenGram.h <<'EOF'
#ifndef OwpenGram_h
#define OwpenGram_h

// OwpenGram Swift module - no public ObjC headers needed
// Swift classes are exposed via @objc

#endif
EOF

# 6. Update BUILD.bazel to include OwpenGram module
# This needs to be done manually or via a more sophisticated patch

echo "Patches applied successfully!"
echo ""
echo "Next steps:"
echo "1. Edit build-system/owpengram-configuration.json with your API credentials"
echo "2. Add OwpenGram module to BUILD.bazel"
echo "3. Update AppDelegate/SceneDelegate to use OwpenGram"
echo "4. Replace app icons in Assets.xcassets"
echo "5. Run: python3 build-system/Make/Make.py --cacheDir=~/telegram-bazel-cache generateProject --configurationPath=build-system/owpengram-configuration.json --xcodeManagedCodesigning"