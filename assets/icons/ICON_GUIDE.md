# Health Connect App Icon Guide

## 📱 Icon Requirements

To generate app icons for your Health Connect application, you need to provide icon images in the following location:

### Required Files:

1. **Main Icon** (Required)
   - Path: `assets/icons/app_icon.png`
   - Size: **1024x1024 pixels** (recommended)
   - Format: PNG with transparency support
   - Description: This is your main app icon that will be used for iOS, Android, Web, and Windows

2. **Foreground Icon** (Optional - for Android Adaptive Icons)
   - Path: `assets/icons/app_icon_foreground.png`
   - Size: **1024x1024 pixels**
   - Format: PNG with transparency
   - Description: Centered icon without background (the blue background will be applied automatically)

## 🎨 Design Recommendations for Health Connect

Since this is a healthcare application, consider these design elements:

- **Colors**: Use the app's primary blue color (#2563EB) as part of the icon
- **Symbols**: Medical cross, heartbeat line, stethoscope, or abstract health symbol
- **Style**: Clean, modern, and professional
- **Text**: Minimal or no text for better visibility at small sizes

## 🚀 How to Generate Icons

### Step 1: Add Your Icon
Place your icon image(s) in:
```
e:\Health Connect\health_connect\assets\icons\app_icon.png
```

### Step 2: Run the Icon Generator
Open terminal in the project directory and run:

```bash
flutter pub get
flutter pub run flutter_launcher_icons
```

### Step 3: Verify
The tool will automatically generate icons for all platforms in the appropriate sizes and formats.

## 📏 Icon Sizes Generated

The flutter_launcher_icons package will automatically create:

- **Android**: Multiple sizes (mdpi, hdpi, xhdpi, xxhdpi, xxxhdpi)
- **iOS**: All required sizes for iPhone and iPad
- **Web**: PWA icons (192x192, 512x512)
- **Windows**: Application icon

## 🔧 Alternative: Quick Test Icon

If you want to test quickly, you can:
1. Download any 1024x1024 PNG image
2. Rename it to `app_icon.png`
3. Place it in `assets/icons/`
4. Run the generator command above

## 📝 Notes

- The adaptive icon configuration ensures your app looks great on Android 8.0+ devices
- The blue background (#2563EB) matches your app's theme color
- Icons are cached by platforms, so changes may take time to appear during development
