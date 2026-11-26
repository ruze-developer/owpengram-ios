# OwpenGram iOS - Build Your Own IPA (Free Apple ID)

This directory contains all the patches and GitHub Actions workflow needed to build an OwpenGram iOS client (IPA) from the Telegram-iOS source code using a **free Apple ID** (no $99/year Developer Program required).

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

---

## 🚀 Quick Start: Build IPA via GitHub Actions (FREE)

### ⚠️ Free Apple ID Limitations
- **Development provisioning profile** — valid **1 year**, install on **your devices only** (max 100)
- **No TestFlight / App Store distribution**
- **No Ad Hoc / Enterprise distribution**
- **Requires one-time setup on a Mac** to create certificates

### 1. Fork this repository
Fork this repo to your GitHub account.

### 2. Get Telegram API Credentials
1. Go to https://my.telegram.org/apps
2. Log in with your Telegram account
3. Create new application → get `api_id` (number) and `api_hash` (string)

### 3. **One-time setup on a Mac** (create Development cert + profile)

> **You only need to do this ONCE.** After that, the GitHub workflow runs automatically.

On a Mac with Xcode:
```bash
# 1. Open Xcode → Preferences → Accounts → Add your Apple ID
# 2. Manage Certificates → + → Apple Development
# 3. Right-click the certificate → Export → DevCert.p12 (set password)
# 4. Apple Developer Portal → Certificates, Identifiers & Profiles → Profiles
# 5. + → iOS App Development → Select your Bundle ID (will be generated randomly)
# 6. Select your Development certificate → Select your devices → Generate
# 6. Download → Development.mobileprovision
```

### 4. Convert to base64 (on Mac):
```bash
base64 -i DevCert.p12 -o cert.txt              # Copy content → APPLE_DEV_CERT
base64 -i Development.mobileprovision -o profile.txt  # Copy content → DEV_PROFILE
```

### 5. Add Required Secrets (4 secrets)
Go to **Settings → Secrets and variables → Actions** → **New repository secret**:

| Secret | Value | Example |
|--------|-------|---------|
| `TELEGRAM_API_ID` | Number from my.telegram.org | `1234567` |
| `TELEGRAM_API_HASH` | String from my.telegram.org | `abcdef123456...` |
| `APPLE_DEV_CERT` | Content of `cert.txt` (base64 .p12) | `MIIJ...` |
| `APPLE_DEV_CERT_PASSWORD` | Password for .p12 | `mypassword123` |
| `DEV_PROFILE` | Content of `profile.txt` (base64 .mobileprovision) | `MIIJ...` |

### 6. Trigger Build
- Go to **Actions** → **Build OwpenGram iOS IPA (Free Apple ID)** → **Run workflow**
- **Version**: `1.0.0`
- **Build number**: `1`
- **Configuration**: `release_arm64` (for real device)
- Click **Run workflow**

### 7. Download IPA
- Wait 15-20 minutes
- **Actions** → latest run → **Artifacts** → `OwpenGram-iOS-release_arm64` → Download `.zip` → extract `.ipa`

### 8. Install on iPhone
- **AltStore** (recommended): Install AltStore on iPhone → `+` → select IPA
- **Sideloadly**: Connect iPhone → drag IPA → Start
- **Xcode**: Window → Devices → `+` → select IPA

> ⚠️ **Development profile expires in 1 year** → re-run the Mac setup step to renew.

---

## 🔧 Local Development (macOS only)

### Prerequisites
- macOS 14+ with Xcode 16+
- **Free Apple ID** with Development certificate + profile created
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

### Build Locally with Development Codesigning
```bash
# Generate Xcode project
python3 build-system/Make/Make.py \
  --cacheDir="$HOME/telegram-bazel-cache" \
  generateProject \
  --configurationPath=build-system/owpengram-configuration.json \
  --codesigningInformationPath=/path/to/codesigning/folder \
  --gitCodesigningType=development

# Build IPA
python3 build-system/Make/Make.py \
  --cacheDir="$HOME/telegram-bazel-cache" \
  build \
  --configurationPath=build-system/owpengram-configuration.json \
  --codesigningInformationPath=/path/to/codesigning/folder \
  --buildNumber=1 \
  --configuration=release_arm64 \
  --gitCodesigningType=development
```

> The `codesigning` folder should contain:
> - `DevCert.p12` — exported Development certificate
> - `Development.mobileprovision` — downloaded Development profile

---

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

---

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

---

## 📋 TODO for Complete Build

- [ ] **MTProto Engine Integration**: Modify mtproto-engine to accept custom server config
- [ ] **App Icons**: Create OwpenGram app icons (1024x1024 + all sizes)
- [ ] **Launch Screen**: Custom launch screen
- [ ] **Localization**: Add Russian/English strings
- [ ] **Settings Integration**: Add "Servers" to Telegram Settings
- [ ] **Push Notifications**: APNs integration for custom servers
- [ ] **Keychain**: Secure storage for server credentials

---

## 🐛 Troubleshooting

### Build Fails: "Telegram_xcodeproj: no such package"
```bash
# Re-run project generation
python3 build-system/Make/Make.py --cacheDir=... generateProject ...
```

### Bazel Version Mismatch
Check `versions.json` for required Bazel version, update `bazelisk-version` in workflow.

### Codesigning Fails
- Ensure `DevCert.p12` password matches `APPLE_DEV_CERT_PASSWORD`
- Ensure `Development.mobileprovision` matches the bundle ID pattern (will be auto-generated)
- Check that the profile includes your test devices

### "Maximum number of apps reached" (Free tier limit)
- Free Apple ID: max 3 apps per 7 days for automatic signing
- With Development profile: no limit (uses explicit profile)

### Submodule Issues
```bash
git submodule update --init --recursive
```

### IPA won't install on iPhone
- Trust developer: Settings → General → VPN & Device Management → Your Apple ID → Trust
- Ensure iPhone is unlocked during install
- Try AltStore instead of Sideloadly
- Ensure device UDID is in the Development provisioning profile

### Provisioning Profile Expired (1 year)
- Re-run the Mac setup step (Xcode → Manage Certificates → renew / Apple Developer → renew profile)
- Re-export .p12 and .mobileprovision
- Update GitHub secrets with new base64 values

---

## 💰 Upgrade Path: Free → Paid Developer Program ($99/year)

| Feature | Free Apple ID (Development) | Paid Developer Program |
|---------|----------------------------|------------------------|
| IPA validity | 1 year (Development profile) | 1 year (Ad Hoc) / Forever (App Store) |
| Device limit | 100 devices | 100 devices (Ad Hoc) / Unlimited (App Store) |
| TestFlight | ❌ | ✅ |
| App Store | ❌ | ✅ |
| Push notifications | Development only | Full (Production) |
| Distribution | Personal devices only | Ad Hoc / Enterprise / App Store |

**To upgrade**: Change workflow to use `APPLE_DISTRIBUTION_CERT`, `APP_STORE_PROFILE` secrets and `--gitCodesigningType=appstore`.

---

## 📄 License

Apache-2.0 (same as Telegram-iOS and OwpenGram Server)

## 🔗 Links

- [OwpenGram Server](https://github.com/owpengram/owpengram-server)
- [Telegram-iOS](https://github.com/TelegramMessenger/Telegram-iOS)
- [OwpenGram Android](https://github.com/owpengram/owpengram-android-client)
- [MTProto Documentation](https://core.telegram.org/mtproto)
- [Apple Developer: Create Development Certificate](https://developer.apple.com/account/resources/certificates/add)
- [Apple Developer: Create Development Profile](https://developer.apple.com/account/resources/profiles/add)