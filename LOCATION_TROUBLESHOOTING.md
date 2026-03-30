# 🔧 Location Permission Troubleshooting Guide

## Problem: App Not Asking for Location Permission

### ✅ Solutions Checklist

#### 1. **Verify Android Permissions**
Check that `AndroidManifest.xml` has location permissions:

```xml
<!-- Location Permissions (Required) -->
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
```

**File**: `android/app/src/main/AndroidManifest.xml`

#### 2. **Enable GPS on Device**
- Pull down notification shade
- Tap "Location" or "GPS" to enable
- Or go to Settings → Location → Turn ON

#### 3. **Check Debug Logs**
Run the app and watch console output:

```bash
flutter run
```

**Expected Debug Output:**
```
DEBUG: Checking location services...
DEBUG: Location service enabled: true
DEBUG: Checking location permission...
DEBUG: Current permission: denied
DEBUG: Permission denied, requesting...
[System shows permission dialog]
DEBUG: After request: whileInUse
DEBUG: Permission granted: whileInUse
DEBUG: Fetching GPS position...
DEBUG: Position fetched - Lat: 9.9312, Lng: 76.2673
```

#### 4. **Permission Already Denied?**
If you previously denied permission:

**Solution A - Reset App Permissions (Android):**
1. Go to Phone Settings
2. Apps → Health Connect → Permissions
3. Tap Location → Select "Allow only while using the app"
4. Restart app

**Solution B - Reinstall App:**
```bash
flutter clean
flutter pub get
flutter run
```

#### 5. **Emulator Issues?**
Android emulators may have GPS disabled by default.

**For Android Emulator:**
1. Open emulator
2. Click three dots (⋮) for Extended Controls
3. Go to "Location"
4. Set a location (e.g., "Mountain View")
5. Make sure GPS is enabled in emulator settings

**For Physical Device:**
- Ensure GPS is turned ON
- Give permission when prompted
- Try outdoors for better GPS signal

### 🐛 Common Issues & Fixes

#### Issue 1: No Permission Dialog Appears
**Symptoms**: 
- Debug shows: `Current permission: denied`
- But no dialog appears

**Cause**: User previously selected "Don't ask again"

**Fix**:
```dart
// The code now handles this with:
if (permission == LocationPermission.deniedForever) {
  // Show message to manually enable in settings
}
```

**Manual Fix**:
1. Settings → Apps → Health Connect
2. Permissions → Location → Allow

#### Issue 2: GPS Disabled Message
**Symptoms**:
- Shows: "Enable GPS to get location"

**Fix**:
1. Pull down notification panel
2. Long-press "Location" tile
3. Turn ON
4. Tap refresh button in app

#### Issue 3: Timeout Error
**Symptoms**:
- Shows: "Tap ↻ to retry"
- Takes too long to fetch

**Causes**:
- Indoors (weak GPS signal)
- Slow device
- Network issues (for geocoding)

**Fixes**:
- Move near window/outdoors
- Wait 15-20 seconds
- Tap refresh button
- Check internet connection (needed for address conversion)

#### Issue 4: Coordinates Instead of Address
**Symptoms**:
- Shows numbers like: "9.9312, 76.2673"

**Cause**: Geocoding failed (needs internet)

**Fix**:
- Turn on mobile data/WiFi
- Tap refresh
- Internet required to convert coordinates to address

### 📱 Testing Steps

#### Step-by-Step Test:

1. **Fresh Install**:
   ```bash
   flutter clean
   flutter pub get
   flutter run
   ```

2. **First Launch**:
   - Should see: "Getting location..."
   - System shows permission dialog
   - Tap "Allow" or "While using the app"
   - Should show your city within 5-10 seconds

3. **If Permission Denied**:
   - Manually enable in Settings
   - Or tap refresh and grant permission

4. **Verify Display**:
   - Success: "Kochi, Kerala" (or your city)
   - Fallback: "9.93, 76.27" (coordinates)
   - Error: "Tap ↻ to retry"

### 🔍 Debug Log Interpretation

| Log Message | Meaning | Action |
|-------------|---------|--------|
| `Location service enabled: false` | GPS is OFF | Enable GPS in device settings |
| `Current permission: denied` | User denied before | Check app permissions in Settings |
| `After request: whileInUse` | Permission granted | Should work now |
| `After request: denied` | User denied again | Need manual Settings change |
| `After request: deniedForever` | "Don't ask again" selected | Manual Settings required |
| `Position fetched` | GPS successful | Working correctly |
| `Geocoding error` | Can't convert to address | Check internet connection |
| `Placemarks found: 0` | No address data | Using coordinates fallback |

### ⚙️ Advanced Debugging

#### Force Permission Request:
Add this temporary button to test:

```dart
ElevatedButton(
  onPressed: () async {
    print('FORCED: Requesting permission...');
    final permission = await Geolocator.requestPermission();
    print('FORCED: Result: $permission');
  },
  child: Text('Test Permission'),
)
```

#### Check All Permission States:
```dart
final permission = await Geolocator.checkPermission();
print('''
Permission Check:
- Value: $permission
- Type: ${permission.runtimeType}
- Is Denied: ${permission == LocationPermission.denied}
- Is WhileInUse: ${permission == LocationPermission.whileInUse}
''');
```

### 🎯 Expected Behavior Flow

```
App Opens
    ↓
Check GPS Enabled? → NO → Show "Enable GPS"
    ↓ YES
Check Permission? → DENIED → Request Permission
    ↓                        ↓
GRANTED                  User Grants
    ↓                        ↓
Fetch GPS              Fetch GPS
    ↓                        ↓
Convert to Address    Convert to Address
    ↓                        ↓
Display City          Display City
```

### 📞 Quick Fix Commands

#### Complete Reset:
```bash
# Clean everything
flutter clean

# Get dependencies
flutter pub get

# Rebuild app
flutter run

# If still not working, try:
adb uninstall com.example.health_connect  # Remove old version
flutter run  # Fresh install
```

#### Check Permissions via ADB:
```bash
# Check current permissions
adb shell dumpsys package com.example.health_connect | grep permission

# Grant location permission manually
adb shell pm grant com.example.health_connect android.permission.ACCESS_FINE_LOCATION
adb shell pm grant com.example.health_connect android.permission.ACCESS_COARSE_LOCATION
```

### ✅ Success Indicators

You'll know it's working when you see:

1. **Console Logs**:
   ```
   DEBUG: Location service enabled: true
   DEBUG: Permission granted: whileInUse
   DEBUG: Position fetched - Lat: X.XXXX, Lng: Y.YYYY
   ```

2. **UI Display**:
   ```
   📍 Kochi, Kerala    🔄
   ```

3. **No Errors**:
   - No red errors in console
   - No crash
   - Smooth loading

### 🆘 Still Not Working?

If none of the above works:

1. **Try Different Device**:
   - Test on physical device instead of emulator
   - Try different Android version

2. **Check Device GPS**:
   - Open Google Maps
   - See if your location shows correctly
   - If not, device GPS issue

3. **Review Code**:
   - Ensure imports are correct
   - Check for typos
   - Verify pubspec.yaml has geolocator

4. **Update Packages**:
   ```bash
   flutter pub upgrade
   flutter pub get
   ```

---

**Most Common Fix**: 
Go to Settings → Apps → Health Connect → Permissions → Location → Allow

**Second Most Common**: 
Enable GPS from notification panel and tap refresh button
