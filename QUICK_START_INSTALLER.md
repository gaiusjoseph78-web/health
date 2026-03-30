# 🚀 Quick Start - Generate Windows Installer

## One-Time Setup ✅ (Already Done!)

Your `pubspec.yaml` is configured with MSIX support.

---

## Generate Your Installer (3 Steps)

### **Step 1: Get Dependencies**
```bash
cd e:\Health Connect\health_connect
flutter pub get
```

### **Step 2: Build Windows App**
```bash
flutter build windows
```

### **Step 3: Create MSIX Installer**
```bash
dart run msix:create
```

---

## 📦 Your Installer Location

After building, find your installer at:

```
e:\Health Connect\health_connect\build\windows\runner\Release\Health Connect.msix
```

---

## ✨ What You Get

✅ Professional `.msix` installer  
✅ Start Menu shortcut  
✅ Desktop icon  
✅ Add/Remove Programs entry  
✅ Auto-updates support  

---

## 🎯 Test Installation

1. **Double-click** `Health Connect.msix`
2. Click **"Install"**
3. Launch from Start Menu or Desktop

---

## 🔧 Common Commands

```bash
# Clean rebuild (recommended if issues occur)
flutter clean
flutter pub get
flutter build windows
dart run msix:create

# Quick rebuild
flutter build windows && dart run msix:create
```

---

## ⚙️ Configuration File

All settings are in `pubspec.yaml`:

```yaml
msix_config:
  display_name: Health Connect
  publisher_display_name: Health Connect Team
  identity_name: com.healthconnect.app
  msix_version: 1.0.0.0
  logo_path: assets/icons/app_icon.png
  install_certificate: true
  create_shortcut: true
```

---

## 📝 Next Steps

1. ✅ Run the 3 commands above
2. ✅ Test the installer on your machine
3. ✅ Test on a clean Windows VM (optional)
4. ✅ Distribute to users!

---

## 🆘 Troubleshooting

**Issue:** Command not found
```bash
flutter pub global activate msix
```

**Issue:** Build fails
```bash
flutter clean
flutter pub get
# Try again
```

**Issue:** Icon missing
- Ensure `assets/icons/app_icon.png` exists
- Must be PNG format, min 256x256px

---

## 📚 Full Documentation

See [`WINDOWS_MSIX_SETUP_GUIDE.md`](./WINDOWS_MSIX_SETUP_GUIDE.md) for complete details.

---

**Ready to ship!** 🎉
