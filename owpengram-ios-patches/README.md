# OwpenGram iOS - Build Your Own IPA

This directory contains all the patches and GitHub Actions workflow needed to build an OwpenGram iOS client (IPA) from the Telegram-iOS source code.

## 📁 Structure

```
owpengram-ios-patches/
├── 01-configuration.patch          # Build configuration changes
├── 02-OwpenGramServer.swift        # Server data model
├── 03-OwpenGramServers.swift       # Server manager (persistence, fetching)
├── 04-ServerSelectViewController.swift  # Server selection UI
├── 05-AddServerViewController.swift     # Add/Edit server UI
├── 06-MTProtoIntegration.swift     # MTProto engine integration
├── 07-AppDelegate.patch            # AppDelegate/SceneDelegate integration
├── apply-patches.sh                # Script to apply patches
└── README.md                       # This file
```

## 🚀 Quick Start: Build IPA via GitHub Actions

### 1. Fork this repository

Fork this repo to your GitHub account.

### 2. Add Required Secrets

Go to **Settings → Secrets and variables → Actions** and add:

| Secret | Description |
|--------|-------------|
| `TELEGRAM_API_ID` | Get from https://my.telegram.org/apps |
| `TELEGRAM_API_HASH` | Get from https://my.telegram.org/apps |
| `APPLE_TEAM_ID` | Your Apple Developer Team ID (from Keychain Access) |
| `APPLE_DISTRIBUTION_CERT` | Base64-encoded .p12 distribution certificate |
| `APPLE_DISTRIBUTION_CERT_PASSWORD` | Password for the .p12 certificate |
| `APP_STORE_PROFILE` | Base64-encoded App Store provisioning profile |
| `DEVELOPMENT_PROFILE` | Base64-encoded Development provisioning profile |

### 3. Trigger Build

Go to **Actions → Build OwpenGram iOS IPA → Run workflow**

- **Version**: e.g., `1.0.0`
- **Build number**: e.g., `1`
- **Configuration**: `release_arm64` (for device), `debug_arm64` (for testing)

### 4. Download IPA

Once the build completes (10-20 minutes), download the IPA from **Artifacts**.

## 🔧 Local Development

### Prerequisites

- macOS 14+ with Xcode 16+
- Apple Developer Account ($99/year)
- Telegram API credentials (https://my.telegram.org/apps)

### Apply Patches Locally

```bash
# Clone Telegram-iOS
git clone --recursive -j8 https://github.com/TelegramMessenger/Telegram-iOS.git
cd Telegram-iOS

# Apply OwpenGram patches
/path/to/owpengram-ios-patches/apply-patches.sh .

# Edit configuration with your credentials
nano build-system/owpengram-configuration.json
```

### Build Locally

```bash
# Generate Xcode project
python3 build-system/Make/Make.py \
  --cacheDir="$HOME/telegram-bazel-cache" \
  generateProject \
  --configurationPath=build-system/owpengram-configuration.json \
  --xcodeManagedCodesigning

# Build IPA
python3 build-system/Make/Make.py \
  --cacheDir="$HOME/telegram-bazel-cache" \
  build \
  --configurationPath=build-system/owpengram-configuration.json \
  --codesigningInformationPath=/path/to/profiles \
  --buildNumber=1 \
  --configuration=release_arm64 \
  --xcodeManagedCodesigning
```

## 📱 What Gets Modified

### Core Components

| File | Purpose |
|------|---------|
| `OwpenGramServer.swift` | Server data model (Codable, Identifiable) |
| `OwpenGramServers.swift` | Manager: persistence, fetching, selection |
| `ServerSelectViewController.swift` | Server list UI (first launch, settings) |
| `AddServerViewController.swift` | Add/Edit server with auto-fetch |
| `MTProtoIntegration.swift` | Bridge to mtproto-engine |

### Key Features Implemented

1. **Built-in Servers**: Official OwpenGram demo + Telegram
2. **Custom Servers**: Add via `host:port` with auto-discovery
3. **Auto-fetch**: GET `/owpengram/server-info` → RSA key, DC ID, name, description, icon
4. **Server Icons**: GET `/owpengram/server-icon` → cached locally
5. **Deep Links**: `owpengram://addserver?host=...&port=...&name=...&rsaPublicKey=...`
6. **Persistence**: UserDefaults + Documents directory for icons
7. **Online Status Check**: HEAD request before joining

### MTProto Integration

The `MTProtoIntegration.swift` provides:
- `MTProtoServerProvider` protocol
- `OwpenGramMTProtoProvider` implementation
- Bridge functions for mtproto-engine (C++)

**To complete MTProto integration**, you need to modify the mtproto-engine submodule:
- `mtproto-engine/Source/Telegram/ConnectionManager.cpp` - use custom server config
- `mtproto-engine/Source/Telegram/Td.cpp` - pass server config on client creation
- Add Swift/ObjC bridge to call `OwpenGramMTProtoProvider.shared.currentServerConfig()`

## 🔐 Required Secrets for GitHub Actions

### Generate Certificates & Profiles

1. **Distribution Certificate** (.p12):
   - Xcode → Preferences → Accounts → Manage Certificates → +
   - Export as .p12, then: `base64 -i Cert.p12 -o cert.txt`

2. **App Store Provisioning Profile**:
   - Apple Developer → Certificates, Identifiers & Profiles → Profiles
   - Download `.mobileprovision`, then: `base64 -i profile.mobileprovision -o profile.txt`

3. **Development Provisioning Profile** (for testing):
   - Same process, but for Development profile

### Add to GitHub Secrets

```
Settings → Secrets and variables → Actions → New repository secret
```

## 🎨 Customization

### App Icons

Replace `Telegram/Resources/Assets.xcassets/AppIcon.appiconset/` with your OwpenGram icons.

### App Name

Update in configuration:
```json
"bundle_id": "org.yourid.OwpenGram"
```

### Colors/Branding

Modify `ServerSelectViewController.swift` and `AddServerViewController.swift` for custom colors.

## 📋 TODO for Complete Build

- [ ] **MTProto Engine Integration**: Modify mtproto-engine to accept custom server config
- [ ] **App Icons**: Create OwpenGram app icons (1024x1024 + all sizes)
- [ ] **Launch Screen**: Custom launch screen
- [ ] **Localization**: Add Russian/English strings
- [ ] **Settings Integration**: Add "Servers" to Telegram Settings
- [ ] **Push Notifications**: APNs integration for custom servers
- [ ] **Keychain**: Secure storage for server credentials

## 🐛 Troubleshooting

### Build Fails: "Telegram_xcodeproj: no such package"
```bash
# Re-run project generation
python3 build-system/Make/Make.py --cacheDir=... generateProject ...
```

### Bazel Version Mismatch
Check `versions.json` for required Bazel version, update `bazelisk-version` in workflow.

### Codesigning Fails
Ensure provisioning profiles match bundle ID and certificates are valid.

### Submodule Issues
```bash
git submodule update --init --recursive
```

## 📄 License

Apache-2.0 (same as Telegram-iOS and OwpenGram Server)

## 🔗 Links

- [OwpenGram Server](https://github.com/owpengram/owpengram-server)
- [Telegram-iOS](https://github.com/TelegramMessenger/Telegram-iOS)
- [OwpenGram Android](https://github.com/owpengram/owpengram-android-client)
- [MTProto Documentation](https://core.telegram.org/mtproto)