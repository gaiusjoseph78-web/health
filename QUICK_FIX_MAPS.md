# URGENT FIX: Google Maps Integration Not Working

## 🔴 Issues Identified:

1. ❌ **Missing import** - `url_launcher` not imported
2. ❌ **Methods not updated** - `_buildHospitalLocationDisplay()` still static
3. ❌ **No `_openGoogleMaps()` method** - Helper function missing

---

## ✅ MANUAL FIX REQUIRED

Since automated tools are failing, please **manually copy-paste** these changes:

---

### STEP 1: Add Import (MANUAL)

**File:** `lib/patient/book_appointment_page.dart`  
**Line:** 6 (after line 5)

**Add this line:**
```dart
import 'package:url_launcher/url_launcher.dart';
```

**Result should look like:**
```dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';  // ← ADD THIS LINE
import 'custom_snackbar_util.dart';
import 'package:health_connect/core/notification_service.dart';
import 'time_slot_selector.dart';
```

---

### STEP 2: Replace Entire Method (MANUAL)

**File:** `lib/patient/book_appointment_page.dart`  
**Lines:** 886-979 (the entire `_buildHospitalLocationDisplay` method)

**DELETE everything from line 886 to 979 and REPLACE with:**

```dart
// Build hospital location display widget with Google Maps integration
Widget _buildHospitalLocationDisplay() {
  if (_selectedHospitalId == null) return const SizedBox.shrink();
  
  final hospital = _hospitals.firstWhere(
    (h) => h['id'] == _selectedHospitalId,
    orElse: () => {},
  );
  
  if (hospital.isEmpty) return const SizedBox.shrink();
  
  final address = hospital['address'] as String? ?? '';
  final distanceDisplay = hospital['distanceDisplay'] as String? ?? '';
  final location = hospital['location'] as GeoPoint?;
  
  // Check if we have valid coordinates
  final hasValidLocation = location != null;
  
  return InkWell(
    onTap: hasValidLocation ? () => _openGoogleMaps(location!, hospital['name']) : null,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: hasValidLocation 
            ? const Color(0xFFF3E8FF).withOpacity(0.5)
            : const Color(0xFFF0F9FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasValidLocation 
              ? const Color(0xFF7C3AED).withOpacity(0.2) 
              : const Color(0xFFBAE6FD),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: hasValidLocation 
                  ? const Color(0xFF7C3AED).withOpacity(0.1) 
                  : const Color(0xFF0EA5E9).withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.location_on,
              color: hasValidLocation ? const Color(0xFFEF4444) : const Color(0xFF0EA5E9),
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Hospital Location',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0369A1),
                      ),
                    ),
                    if (hasValidLocation) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF7C3AED).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.map,
                              color: Color(0xFF7C3AED),
                              size: 12,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Tap to open',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF7C3AED),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  address.isNotEmpty ? address : 'Address not available',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF0C4A6E),
                    height: 1.4,
                  ),
                ),
                if (distanceDisplay.isNotEmpty && hasValidLocation) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.near_me,
                          color: Color(0xFF16A34A),
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$distanceDisplay from your location',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF16A34A),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (hasValidLocation) ...[
            const SizedBox(width: 8),
            const Icon(
              Icons.open_in_new,
              size: 16,
              color: Colors.grey,
            ),
          ],
        ],
      ),
    ),
  );
}

// 🗺️ Open Google Maps with hospital coordinates
Future<void> _openGoogleMaps(GeoPoint location, String hospitalName) async {
  try {
    // Create Google Maps URL with exact coordinates
    final String googleMapsUrl = 
        'https://www.google.com/maps/search/?api=1&query=${location.latitude},${location.longitude}';
    final Uri url = Uri.parse(googleMapsUrl);

    // Check if we can launch the URL
    if (await canLaunchUrl(url)) {
      // Launch in external application (Google Maps app if installed)
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        _showSnackBar(
          message: 'Could not open maps. Please install Google Maps.',
          backgroundColor: Colors.red,
          icon: Icons.error_outline,
        );
      }
    }
  } catch (e) {
    print('Error opening Google Maps: $e');
    if (mounted) {
      _showSnackBar(
        message: 'Failed to open maps: ${e.toString()}',
        backgroundColor: Colors.red,
        icon: Icons.error_outline,
      );
    }
  }
}
```

---

### STEP 3: Verify Hospital Data Includes Location

**File:** `lib/patient/book_appointment_page.dart`  
**Find:** `_fetchHospitals()` method (around line 430-460)

**Make sure this section includes the location field:**

```dart
return {
  'id': doc.id,
  'name': data['hospitalName'] ?? 'Unknown Hospital',
  'address': data['address'] ?? data['district'] ?? '',
  'location': data['location'], // ← MUST HAVE THIS LINE
  'distanceDisplay': distanceDisplay,
};
```

---

## 🧪 TESTING AFTER MANUAL FIX

1. **Save all files**
2. **Run in terminal:**
   ```bash
   flutter pub get
   flutter run
   ```

3. **Test the feature:**
   - Open Book Appointment page
   - Select a hospital
   - Look for purple-tinted location box
   - Tap the box
   - Google Maps should open

---

## 🔴 IF STILL NOT WORKING:

### Check 1: Verify Import
Open `book_appointment_page.dart` and confirm line 6 says:
```dart
import 'package:url_launcher/url_launcher.dart';
```

### Check 2: Verify Methods Exist
Search for these method names in the file:
- `_buildHospitalLocationDisplay` ✓
- `_openGoogleMaps` ✓

### Check 3: Check for Errors
Run:
```bash
flutter analyze
```

Look for errors related to:
- `url_launcher` not found
- `canLaunchUrl` undefined
- `launchUrl` undefined

### Check 4: Android Configuration

**File:** `android/app/src/main/AndroidManifest.xml`

Add inside `<manifest>` tag:
```xml
<uses-permission android:name="android.permission.INTERNET"/>
<queries>
  <intent>
    <action android:name="android.intent.action.VIEW"/>
    <data android:scheme="https"/>
  </intent>
</queries>
```

### Check 5: iOS Configuration

**File:** `ios/Info.plist`

Add:
```xml
<key>LSApplicationQueriesSchemes</key>
<array>
  <string>https</string>
</array>
```

---

## 💬 WHAT TO TELL ME:

After trying these steps, let me know:

1. ✅ Did you add the import successfully?
2. ✅ Did you replace the method?
3. ✅ Any errors showing up?
4. ✅ What happens when you tap the location box?
5. ✅ Screenshot of any errors

I'll help you debug further! 🛠️
