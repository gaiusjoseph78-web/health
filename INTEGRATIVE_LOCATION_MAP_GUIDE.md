# Interactive Hospital Location Map Integration

## ✅ Step 1: Add Dependency (COMPLETED)

Added to `pubspec.yaml`:
```yaml
dependencies:
  url_launcher: ^6.3.1
```

**Run:** `flutter pub get`

---

## 📝 Step 2: Update Imports

Add this import to `book_appointment_page.dart`:

```dart
import 'package:url_launcher/url_launcher.dart';
```

**Location:** Line 6 (after geolocator import)

---

## 🗺️ Step 3: Add Helper Method

Add this method to `_BookAppointmentPageState` class (around line 885):

```dart
// 🗺️ Helper function to open Google Maps
Future<void> _openMap(GeoPoint location, String hospitalName) async {
  final String googleMapsUrl = "https://www.google.com/maps/search/?api=1&query=${location.latitude},${location.longitude}";
  final Uri url = Uri.parse(googleMapsUrl);

  if (await canLaunchUrl(url)) {
    await launchUrl(url, mode: LaunchMode.externalApplication);
  } else {
    _showSnackBar(message: "Could not open maps", backgroundColor: Colors.red);
  }
}
```

---

## 🏥 Step 4: Update Hospital Data Fetching

Update `_fetchHospitals()` method to include location GeoPoint:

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
      'location': data['location'], // ← IMPORTANT: Include GeoPoint
      'distanceDisplay': distanceDisplay,
    };
  }).toList();
  
  _isLoadingHospitals = false;
});
```

---

## 💎 Step 5: Replace Location Display Widget

Replace `_buildHospitalLocationDisplay()` method with this interactive version:

```dart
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
  
  // Show interactive map button only if location exists
  if (location != null) {
    return InkWell(
      onTap: () => _openMap(location, hospital['name']),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF3E8FF).withOpacity(0.5), // Soft purple tint
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF7C3AED).withOpacity(0.2)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF7C3AED).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.location_on,
                color: Color(0xFFEF4444), // Red pin
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Hospital Location',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF7C3AED),
                    ),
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
                  if (distanceDisplay.isNotEmpty) ...[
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
                  const SizedBox(height: 6),
                  Text(
                    '🗺️ Tap to view on Google Maps',
                    style: TextStyle(
                      fontSize: 12,
                      color: const Color(0xFF7C3AED).withOpacity(0.8),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.open_in_new,
              size: 16,
              color: Colors.grey,
            ),
          ],
        ),
      ),
    );
  }
  
  // Fallback: Show non-interactive version if no location
  return Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFF0F9FF),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFBAE6FD)),
    ),
    child: Row(
      children: [
        const Icon(Icons.location_on, color: Colors.grey),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            address.isNotEmpty ? address : 'Location not set',
            style: const TextStyle(fontSize: 14),
          ),
        ),
      ],
    ),
  );
}
```

---

## 🎯 Key Features Implemented:

### 1. **Contextual Visibility**
- ✅ Hidden until hospital is selected
- ✅ Appears automatically when selection changes

### 2. **Interactive Elements**
- ✅ **InkWell ripple effect** on tap
- ✅ **Opens Google Maps** app (or browser)
- ✅ **External launch mode** for native experience

### 3. **Visual Feedback**
- ✅ **Purple theme** matching app design
- ✅ **Red location pin** icon
- ✅ **Distance badge** in green
- ✅ **"Tap to view" hint** text
- ✅ **External link icon** indicating action

### 4. **Smart Routing**
- ✅ Uses **GeoPoint coordinates** from Firestore
- ✅ Generates **precise Google Maps URL**
- ✅ Handles **missing location gracefully**

---

## 📱 User Experience Flow:

```
User Selects Hospital
     ↓
Location Card Appears
├─ 📍 Red Pin Icon
├─ Hospital Address
├─ 📏 Distance Badge (if GPS available)
├─ 🗺️ "Tap to view on Google Maps"
└─ 🔗 External Link Icon
     ↓
User Taps Card
     ↓
Google Maps Opens
├─ Shows exact hospital location
└─ Provides navigation options
```

---

## 🔧 Platform Configuration:

### Android (`android/app/src/main/AndroidManifest.xml`)

Add these permissions inside `<manifest>` tag:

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

## ✅ Testing Checklist:

- [ ] Run `flutter pub get`
- [ ] Select a hospital
- [ ] Verify location card appears
- [ ] Tap the card
- [ ] Confirm Google Maps opens
- [ ] Check coordinates are correct
- [ ] Test on physical device
- [ ] Test fallback when location missing

---

## 🎨 Visual Design:

**Container Styling:**
- Background: Light purple tint (`#F3E8FF` at 50% opacity)
- Border: Purple border (`#7C3AED` at 20% opacity)
- Corner radius: 12px
- Padding: 16px all sides

**Icon Styling:**
- Location pin: Red (`#EF4444`), 24px
- Distance icon: Green (`#16A34A`), 14px
- External link: Grey, 16px

**Text Hierarchy:**
- Title: 13px, Bold, Purple (`#7C3AED`)
- Address: 14px, Regular, Dark Blue (`#0C4A6E`)
- Distance: 12px, Semi-bold, Green (`#16A34A`)
- Hint: 12px, Medium, Purple tint

---

## 🚀 Benefits:

| Feature | Benefit |
|---------|---------|
| **One-Tap Navigation** | Users can instantly get directions |
| **Native App Launch** | Opens actual Google Maps app |
| **Precise Coordinates** | Uses exact hospital GPS location |
| **Visual Clarity** | Clear indication it's clickable |
| **Graceful Fallback** | Works even without location data |

---

## 📋 Next Steps:

1. ✅ Dependency added to `pubspec.yaml`
2. ⏳ Run `flutter pub get`
3. ⏳ Add import statement
4. ⏳ Add `_openMap` helper method
5. ⏳ Update `_fetchHospitals` to include location
6. ⏳ Replace `_buildHospitalLocationDisplay` method
7. ⏳ Add platform configurations
8. ⏳ Test on device

---

**Last Updated:** March 23, 2026  
**Feature:** Interactive Hospital Location Map Integration
