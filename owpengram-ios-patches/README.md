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
- **IPA expires in 7 days** — must reinstall/re-sign weekly
- **Max 3 apps** per Apple ID
- **No TestFlight / App Store distribution**
- **Only for personal devices** (not for sharing)

### 1. Fork this repository
Fork this repo to your GitHub account.

### 2. Get Telegram API Credentials
1. Go to https://my.telegram.org/apps
2. Log in with your Telegram account
3. Create new application → get `api_id` (number) and `api_hash` (string)

### 3. Create App-Specific Password for Apple ID
1. Go to https://appleid.apple.com → Sign in
2. **Security** → **App-Specific Passwords** → **Generate Password**
3. Label: `GitHub Actions`
4. Copy the password (format: `xxxx-xxxx-xxxx-xxxx`)

### 4. Add Required Secrets (only 4!)
Go to **Settings → Secrets and variables → Actions** → **New repository secret**:

| Secret | Value | Example |
|--------|-------|---------|
| `TELEGRAM_API_ID` | Number from my.telegram.org | `1234567` |
| `TELEGRAM_API_HASH` | String from my.telegram.org | `abcdef1234567890abcdef1234567890` |
| `APPLE_ID` | Your Apple ID email | `you@gmail.com` |
| `APPLE_ID_PASSWORD` | **App-Specific Password** (not main password!) | `abcd-efgh-ijkl-mnop` |

### 5. Trigger Build
- Go to **Actions** → **Build OwpenGram iOS IPA (Free Apple ID)** → **Run workflow**
- **Version**: `1.0.0`
- **Build number**: `1`
- **Configuration**: `release_arm64` (for real device)
- Click **Run workflow**

### 6. Download IPA
- Wait 15-20 minutes
- **Actions** → latest run → **Artifacts** → `OwpenGram-iOS-release_arm64` → Download `.zip` → extract `.ipa`

### 7. Install on iPhone
- **AltStore** (recommended): Install AltStore on iPhone → `+` → select IPA
- **Sideloadly**: Connect iPhone → drag IPA → Start
- **Xcode**: Window → Devices → `+` → select IPA

> ⚠️ **After 7 days**: App stops opening. Re-run workflow → download new IPA → reinstall.

---

## 🔧 Local Development (macOS only)

### Prerequisites
- macOS 14+ with Xcode 16+
- **Free Apple ID** (no $99 needed)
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

### Build Locally with Free Apple ID
```bash
# Generate Xcode project
python3 build-system/Make/Make.py \
  --cacheDir="$HOME/telegram-bazel-cache" \
  generateProject \
  --configurationPath=build-system/owpengram-configuration.json \
  --xcodeManagedCodesigning \
  --appleId="your@email.com" \
  --appleIdPassword="xxxx-xxxx-xxxx-xxxx"

# Build IPA
python3 build-system/Make/Make.py \
  --cacheDir="$HOME/telegram-bazel-cache" \
  build \
  --configurationPath=build-system/owpengram-configuration.json \
  --buildNumber=1 \
  --configuration=release_arm64 \
  --xcodeManagedCodesigning \
  --appleId="your@email.com" \
  --appleIdPassword="xxxx-xxxx-xxxx-xxxx"
```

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

### Codesigning Fails with Free Apple ID
- Ensure App-Specific Password is correct (not main password)
- Check Apple ID has 2FA enabled
- Try `--appleIdPassword` without special characters if issues

### "Maximum number of apps reached" (Free tier limit)
- Free Apple ID: max 3 apps per 7 days
- Wait for old apps to expire or revoke in Xcode → Preferences → Accounts

### Submodule Issues
```bash
git submodule update --init --recursive
```

### IPA won't install on iPhone
- Trust developer: Settings → General → VPN & Device Management → Your Apple ID → Trust
- Ensure iPhone is unlocked during install
- Try AltStore instead of Sideloadly

---

## 💰 Upgrade Path: Free → Paid Developer Program ($99/year)

| Feature | Free Apple ID | Paid Developer Program |
|---------|---------------|------------------------|
| IPA validity | 7 days | 1 year (Ad Hoc) / Forever (App Store) |
| Apps per account | 3 | Unlimited |
| TestFlight | ❌ | ✅ |
| App Store | ❌ | ✅ |
| Push notifications | Limited | Full |
| Multiple devices | Manual re-sign | Provisioning profile |

**To upgrade**: Change workflow to use `APPLE_TEAM_ID`, `APPLE_DISTRIBUTION_CERT`, `DEVELOPMENT_PROFILE` secrets (see git history for previous workflow version).

---

## 📄 License

Apache-2.0 (same as Telegram-iOS and OwpenGram Server)

## 🔗 Links

- [OwpenGram Server](https://github.com/owpengram/owpengram-server)
- [Telegram-iOS](https://github.com/TelegramMessenger/Telegram-iOS)
- [OwpenGram Android](https://github.com/owpengram/owpengram-android-client)
- [MTProto Documentation](https://core.telegram.org/mtproto)
- [Apple ID App-Specific Passwords](https://support.apple.com/en-us/HT204397)