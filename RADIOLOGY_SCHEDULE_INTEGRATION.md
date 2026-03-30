# 🏥 Radiology Schedule - Quick Integration Guide

## For Hospital Admin Dashboard

### Step 1: Add Navigation Button

In your hospital dashboard or settings page, add a button to access the radiology schedule configuration:

```dart
import 'package:flutter/material.dart';
import '../hospital/hospital_radiology_schedule_page.dart';

// In your hospital admin UI:
ElevatedButton.icon(
  onPressed: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => HospitalRadiologySchedulePage(
          hospitalId: currentHospitalId, // Your logged-in hospital's ID
        ),
      ),
    );
  },
  icon: const Icon(Icons.calendar_month, color: Colors.white),
  label: const Text('Configure Radiology Schedule'),
  style: ElevatedButton.styleFrom(
    backgroundColor: const Color(0xFF0D719C),
    foregroundColor: Colors.white,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    ),
  ),
)
```

### Step 2: Get Hospital ID

Make sure you have the current hospital's ID. Common patterns:

```dart
// If using Firebase Auth:
final currentUserId = FirebaseAuth.instance.currentUser!.uid;

// Or from your app state/provider:
final hospitalId = hospitalProvider.currentHospitalId;

// Or passed from previous screen:
final hospitalId = ModalRoute.of(context)!.settings.arguments as String;
```

---

## For Patient App Integration

The patient booking page is **already updated**! No additional integration needed.

When patients navigate to the radiology booking page:
1. They select scan type → hospital → date
2. Time slots automatically load based on hospital's configuration
3. SmartCare plan status is checked automatically
4. Available slots are displayed with appropriate theme

If you want to manually trigger slot fetching (advanced):

```dart
// The page automatically calls this when date/hospital changes:
_fetchAvailableTimeSlots();
```

---

## Firestore Setup

### Option 1: Let Hospitals Configure via UI (Recommended)
Hospitals use the `HospitalRadiologySchedulePage` to set up their schedule. The data is automatically saved to:

```javascript
accounts/{hospitalId}/radiologySchedule
```

### Option 2: Pre-populate via Script

If you want to set default schedules for existing hospitals:

```javascript
// Firebase Console or Admin SDK
const hospitalRef = admin.firestore().collection('accounts').doc(hospitalId);

await hospitalRef.update({
  radiologySchedule: {
    Monday: {
      enabled: true,
      timeSlots: ['09:00 AM', '10:00 AM', '11:00 AM', '02:00 PM', '03:00 PM']
    },
    Tuesday: {
      enabled: true,
      timeSlots: ['09:00 AM', '10:00 AM', '11:00 AM']
    },
    Wednesday: {
      enabled: false,
      timeSlots: []
    },
    Thursday: {
      enabled: true,
      timeSlots: ['09:00 AM', '10:00 AM', '02:00 PM']
    },
    Friday: {
      enabled: true,
      timeSlots: ['09:00 AM', '10:00 AM', '11:00 AM']
    },
    Saturday: {
      enabled: false,
      timeSlots: []
    },
    Sunday: {
      enabled: false,
      timeSlots: []
    }
  },
  updatedAt: admin.firestore.FieldValue.serverTimestamp()
});
```

---

## Testing the Feature

### Test Scenario 1: Hospital Without Schedule
1. Hospital hasn't configured radiology schedule yet
2. Patient selects hospital and date
3. Result: "No time slots available" message appears
4. Hospital should configure schedule first

### Test Scenario 2: Hospital With Schedule (Regular Patient)
1. Hospital has configured time slots
2. Regular patient (no SmartCare) books appointment
3. Result: Only unbooked slots are shown (blue theme)

### Test Scenario 3: Hospital With Schedule (SmartCare Patient)
1. Hospital has configured time slots
2. SmartCare plan holder books appointment
3. Result: ALL slots shown (purple theme), even if some are booked by others

### Test Scenario 4: SmartCare Plan Expiry
1. Patient had active SmartCare plan
2. Plan expires during testing
3. Result: UI automatically reverts to blue theme and shows only available slots

---

## Common Issues & Solutions

### Issue 1: "No time slots available"
**Cause:** Hospital hasn't configured schedule yet  
**Solution:** Navigate to schedule page and add time slots for that day

### Issue 2: Time slots not loading
**Cause:** Date not selected or hospital not selected  
**Solution:** Ensure both date and hospital are selected first

### Issue 3: SmartCare badge not showing
**Cause:** No active plan or Firestore query error  
**Solution:** Check Firestore rules and verify plan exists with correct fields

### Issue 4: Can't save schedule
**Cause:** Firestore permissions or network issue  
**Solution:** Check Firebase console logs and internet connection

---

## UI Customization

### Change Theme Color
Edit the primary color in `hospital_radiology_schedule_page.dart`:

```dart
// Replace all instances of:
const Color(0xFF0D719C)  // Current teal

// With your brand color:
const Color(0xFFYOURCOLOR)  // Your color
```

### Change SmartCare Badge
Edit the badge appearance in `radiology_booking_page.dart`:

```dart
// Find the SmartCare badge section in _buildTimeSlotSelector()
Container(
  // ... customize gradient, border, icons here
)
```

### Add More Days/Holidays
Edit the `daysOfWeek` list:

```dart
final List<String> daysOfWeek = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
  // Add custom days if needed
];
```

---

## API Reference

### HospitalRadiologySchedulePage

**Parameters:**
- `hospitalId` (required): The hospital's unique identifier

**Returns:**
- Widget: Full-page schedule configuration UI

**Example:**
```dart
HospitalRadiologySchedulePage(hospitalId: 'abc123')
```

### Key Methods in Patient Booking Page

**`_checkSmartCarePlan()`**
- Checks if patient has active SmartCare plan
- Sets `hasActiveSmartPlan` boolean

**`_fetchAvailableTimeSlots()`**
- Fetches hospital's configured slots
- Filters based on SmartCare status
- Updates `availableTimeSlots` list

**`_buildTimeSlotSelector()`**
- Returns the time slot selection widget
- Shows loading/empty/full states
- Displays SmartCare badge if applicable

---

## Performance Tips

1. **Cache SmartCare Status**: Don't re-check on every rebuild
2. **Debounce Slot Fetching**: Wait for user to finish date selection
3. **Use FutureBuilder**: Let Flutter handle async state
4. **Limit Query Results**: Use `.limit(1)` for plan checks
5. **Index Firestore**: Add composite indexes for complex queries

---

## Security Considerations

### Firestore Rules Example:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    
    // Allow hospitals to update their own schedule
    match /accounts/{hospitalId} {
      allow update: if request.auth != null 
                    && request.auth.uid == hospitalId;
    }
    
    // Allow patients to read hospital schedules
    match /accounts/{hospitalId} {
      allow read: if request.auth != null;
    }
    
    // Allow authenticated users to create radiology appointments
    match /radiology_appointments/{appointmentId} {
      allow create: if request.auth != null;
    }
  }
}
```

---

## Next Steps

1. ✅ Test with real hospital accounts
2. ✅ Configure sample schedules
3. ✅ Test patient booking flow end-to-end
4. ✅ Verify SmartCare integration
5. ✅ Deploy to production
6. ✅ Monitor usage analytics

---

## Support

For issues or questions:
- Check `RADIOLOGY_TIME_SLOT_COMPLETE.md` for full documentation
- Review `RADIOLOGY_TIME_SLOT_IMPLEMENTATION.md` for implementation details
- Inspect Firestore console for data structure
- Check Flutter/Dart console for runtime errors

🎉 **Happy Scheduling!**
