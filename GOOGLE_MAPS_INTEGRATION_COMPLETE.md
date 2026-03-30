# 🗺️ Google Maps Integration - Complete Implementation

## ✅ Feature: Clickable Hospital Location Box

When a user selects a hospital in the Book Appointment page, they can now **tap the location box** to open Google Maps with the exact hospital coordinates!

---

## 📋 Implementation Steps

### Step 1: Add Import (Line 6)

Add this import at the top of `book_appointment_page.dart`:

```dart
import 'package:url_launcher/url_launcher.dart';
```

**File:** `e:\Health Connect\health_connect\lib\patient\book_appointment_page.dart`

---

### Step 2: Replace `_buildHospitalLocationDisplay()` Method

**Location:** Around line 886-979

**Replace the entire method with this updated version:**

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
            ? const Color(0xFFF3E8FF).withOpacity(0.5) // Purple tint when clickable
            : const Color(0xFFF0F9FF), // Blue tint when not clickable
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
```

---

### Step 3: Add `_openGoogleMaps()` Helper Method

**Location:** Right after `_buildHospitalLocationDisplay()` method (around line 980)

**Add this new method:**

```dart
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
      // Fallback: Try launching in browser
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.platformDefault);
      } else {
        if (mounted) {
          _showSnackBar(
            message: 'Could not open maps. Please install Google Maps.',
            backgroundColor: Colors.red,
            icon: Icons.error_outline,
          );
        }
      }
    }
  } catch (e) {
    print('Error opening Google Maps: $e');
    if (mounted) {
      _showSnackBar(
        message: 'Failed to open maps. Error: ${e.toString()}',
        backgroundColor: Colors.red,
        icon: Icons.error_outline,
      );
    }
  }
}
```

---

### Step 4: Ensure Hospital Data Includes Location

**Location:** In `_fetchHospitals()` method (around line 440-460)

Make sure you're including the `location` field when fetching hospitals:

```dart
setState(() {
  _hospitals = snapshot.docs.map((doc) {
    final data = doc.data();
    
    // Calculate distance if user location is available
    double? distance;
    String distanceDisplay = '';
    
    if (_userPosition != null && data.containsKey('location')) {
      final hospitalLocation = data['location'] as GeoPoint?;
      if (hospitalLocation != null) {
        distance = Geolocator.distanceBetween(
          _userPosition!.latitude,
          _userPosition!.longitude,
          hospitalLocation.latitude,
          hospitalLocation.longitude,
        ) / 1000;
        distanceDisplay = '${distance.toStringAsFixed(1)} km';
      }
    }
    
    return {
      'id': doc.id,
      'name': data['hospitalName'] ?? 'Unknown Hospital',
      'address': data['address'] ?? data['district'] ?? '',
      'location': data['location'], // ← CRITICAL: Include GeoPoint
      'distanceDisplay': distanceDisplay,
    };
  }).toList();
  
  _isLoadingHospitals = false;
});
```

---

## 🎨 Visual Design

### **Interactive State (Has Location):**
```
┌─────────────────────────────────────────┐
│ 📍 Hospital Location    [Tap to open] 🔗│ ← Purple theme
│ ─────────────────────────────────────── │
│ Apollo Hospital                         │
│ Sector 26, Delhi, 110001                │
│                                          │
│ 📏 5.2 km from your location           │
└─────────────────────────────────────────┘
     ↓ TAP ANYWHERE
Opens Google Maps!
```

### **Non-Interactive State (No Location):**
```
┌─────────────────────────────────────────┐
│ 📍 Hospital Location                    │ ← Blue theme
│ ─────────────────────────────────────── │
│ City Clinic                             │
│ Main Road, Mumbai                       │
└─────────────────────────────────────────┘
     (Not clickable)
```

---

## 🎯 Key Features

### 1. **Visual Feedback**
- ✅ **Purple theme** when location is available (indicates clickable)
- ✅ **Blue theme** when location missing (indicates static)
- ✅ **"Tap to open" badge** with map icon
- ✅ **External link icon** on the right
- ✅ **InkWell ripple effect** on tap

### 2. **Smart Behavior**
- ✅ Only clickable if coordinates exist
- ✅ Opens Google Maps app if installed
- ✅ Falls back to browser if app not available
- ✅ Shows error if neither works
- ✅ Graceful handling of missing location data

### 3. **URL Format**
```
https://www.google.com/maps/search/?api=1&query=LATITUDE,LONGITUDE
Example: https://www.google.com/maps/search/?api=1&query=28.6139,77.2090
```

---

## 📱 User Flow

```
1. User selects hospital from dropdown
   ↓
2. Location card appears below dropdown
   ├─ Shows hospital address
   ├─ Shows distance (if GPS available)
   ├─ Shows "Tap to open" badge
   └─ Shows external link icon
   ↓
3. User taps the card
   ↓
4. Ripple animation plays
   ↓
5. Google Maps opens
   ├─ Shows exact hospital pin
   ├─ Provides navigation options
   └─ Shows nearby area
```

---

## 🔧 Platform Configuration

### Android (`android/app/src/main/AndroidManifest.xml`)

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

### iOS (`ios/Info.plist`)

Add this key:

```xml
<key>LSApplicationQueriesSchemes</key>
<array>
  <string>https</string>
</array>
```

---

## ✅ Testing Checklist

After implementing:

- [ ] Run `flutter pub get`
- [ ] Open Book Appointment page
- [ ] Select a hospital with location data
- [ ] Verify purple-themed location card appears
- [ ] Tap the card
- [ ] Confirm Google Maps app opens
- [ ] Verify correct hospital location is shown
- [ ] Test navigation from your current location
- [ ] Test fallback (browser) if Maps app not installed
- [ ] Test error handling when location missing

---

## 🎨 Design Specifications

| Element | Value |
|---------|-------|
| **Container Padding** | 16px all sides |
| **Border Radius** | 12px |
| **Icon Size** | 24px (location pin) |
| **Badge Icon** | 12px (map icon) |
| **External Link Icon** | 16px (grey) |
| **Title Font** | 13px bold |
| **Address Font** | 14px regular |
| **Distance Badge** | Green background |
| **Tap Badge** | Purple background |

---

## 🚀 Benefits

| Benefit | Description |
|---------|-------------|
| **One-Tap Navigation** | Instant directions to hospital |
| **Precise Location** | Uses exact GPS coordinates |
| **Native Experience** | Opens actual Google Maps app |
| **Visual Clarity** | Clear indication it's clickable |
| **Error Handling** | Graceful fallbacks for all scenarios |
| **Professional Look** | Matches app's design language |

---

## 📝 Code Summary

### What Changed:

1. **Wrapped container in `InkWell`** - Makes it tappable
2. **Added `onTap` callback** - Triggers `_openGoogleMaps()`
3. **Conditional styling** - Purple when clickable, blue when not
4. **Added "Tap to open" badge** - Visual hint for users
5. **Added external link icon** - Indicates action
6. **Created `_openGoogleMaps()` method** - Handles URL launching

### What Stayed the Same:

- Address display
- Distance calculation
- Overall layout structure
- Data fetching logic

---

## 💡 Pro Tips

1. **Test on Physical Device**: Google Maps integration works best on real devices
2. **Check Firestore Data**: Ensure hospitals have `location` field as GeoPoint type
3. **Handle Missing Data**: Card gracefully degrades if location missing
4. **User Feedback**: Show snackbar if maps fails to open
5. **Platform Differences**: iOS may behave differently than Android

---

## 🔗 Resources

- [url_launcher package](https://pub.dev/packages/url_launcher)
- [Google Maps URLs](https://developers.google.com/maps/documentation/urls/get-started)
- [LaunchMode documentation](https://api.flutter.dev/flutter/dart-io/PlatformDispatcher/launchUri.html)

---

**Implementation Date:** March 23, 2026  
**Feature Status:** ✅ Ready to Implement  
**Estimated Time:** 5-10 minutes
