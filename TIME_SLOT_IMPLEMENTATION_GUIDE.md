# Time Slot Selection Implementation Guide

## 📋 Overview
This guide shows how to replace the manual time picker with pre-defined time slots in the appointment booking page.

---

## ✅ Files Created

1. **`time_slot_selector.dart`** - Reusable widget and slot fetching logic
2. **This guide** - Step-by-step integration instructions

---

## 🔧 Changes Required in `book_appointment_page.dart`

### Step 1: Add Import (Line 7)

**Add this line:**
```dart
import 'time_slot_selector.dart'; // Added time slot selector
```

### Step 2: Update State Variables (Lines 34-37)

**Replace:**
```dart
String? _selectedHospitalId;
String? _selectedDoctorId;
DateTime? _selectedDate;
TimeOfDay? _selectedTime;
```

**With:**
```dart
String? _selectedHospitalId;
String? _selectedDoctorId;
DateTime? _selectedDate;
String? _selectedTimeSlot; // Changed from TimeOfDay to String for time slots
List<String> _availableTimeSlots = []; // Available slots for selected date
bool _isLoadingSlots = false;
```

### Step 3: Add Method to Fetch Slots (After initState, around line 150)

**Add this new method:**
```dart
Future<void> _fetchAvailableSlots() async {
  if (_selectedDoctorId == null || _selectedDate == null) {
    setState(() {
      _availableTimeSlots = [];
      _selectedTimeSlot = null;
    });
    return;
  }

  setState(() {
    _isLoadingSlots = true;
  });

  try {
    final slots = await fetchAvailableTimeSlots(
      doctorId: _selectedDoctorId!,
      date: _selectedDate!,
    );

    setState(() {
      _availableTimeSlots = slots;
      _isLoadingSlots = false;
      
      // Clear selected slot if it's no longer available
      if (_selectedTimeSlot != null && !_availableTimeSlots.contains(_selectedTimeSlot)) {
        _selectedTimeSlot = null;
      }
    });
  } catch (e) {
    print('Error fetching slots: $e');
    setState(() {
      _isLoadingSlots = false;
      _availableTimeSlots = [];
    });
  }
}
```

### Step 4: Trigger Slot Fetching When Date/Doctor Changes

Find where `_selectedDate` is set (in `_selectDate` method) and add slot fetching:

**Update the `_selectDate` method:**
```dart
Future<void> _selectDate(BuildContext context) async {
  final DateTime? picked = await showDatePicker(
    context: context,
    initialDate: _selectedDate ?? DateTime.now(),
    firstDate: DateTime.now(),
    lastDate: DateTime.now().add(const Duration(days: 365)),
    builder: (context, child) {
      return Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: Color(0xFF2563EB),
            onPrimary: Colors.white,
          ),
        ),
        child: child!,
      );
    },
  );
  
  if (picked != null) {
    setState(() {
      _selectedDate = picked;
      _selectedTimeSlot = null; // Clear time slot when date changes
    });
    
    // Fetch available slots for the new date
    await _fetchAvailableSlots();
  }
}
```

Also trigger when doctor is selected. Find where `_selectedDoctorId` is set and add:
```dart
await _fetchAvailableSlots();
```

### Step 5: Replace Time Picker UI with Time Slot Selector (Around line 1355)

**Replace the entire InkWell time picker widget** (lines 1355-1410 approximately) with:

```dart
// Time Slot Selector
TimeSlotSelector(
  selectedSlot: _selectedTimeSlot,
  availableSlots: _availableTimeSlots,
  isLoading: _isLoadingSlots,
  onSlotSelected: (slot) {
    setState(() {
      _selectedTimeSlot = slot;
    });
  },
),
const SizedBox(height: 24),
```

### Step 6: Update Validation (Around line 681)

**Replace:**
```dart
if (_selectedTime == null) {
  CustomSnackBarUtil.showInfo(
    context,
    message: "Please select a time",
  );
  return;
}
```

**With:**
```dart
if (_selectedTimeSlot == null) {
  CustomSnackBarUtil.showInfo(
    context,
    message: "Please select a time slot",
  );
  return;
}
```

### Step 7: Update Appointment Data Saving (Around line 210-220)

**Replace:**
```dart
// Format time before async operations
final formattedTime = _selectedTime!.format(context);

final appointmentData = {
  ...
  'appointmentTime': formattedTime,
  ...
};
```

**With:**
```dart
// Use selected time slot directly
final appointmentData = {
  ...
  'appointmentTime': _selectedTimeSlot, // Store the time slot string
  ...
};
```

### Step 8: Remove Old Time Picker Method (Around line 623-645)

**Delete or comment out the entire `_selectTime` method:**
```dart
// DEPRECATED - No longer using manual time picker
// Future<void> _selectTime(BuildContext context) async {
//   final TimeOfDay? picked = await showTimePicker(...);
//   ...
// }
```

### Step 9: Update Success Message (Around line 728, 769)

**Replace:**
```dart
_selectedTime = null;
```

**With:**
```dart
_selectedTimeSlot = null;
_availableTimeSlots = [];
```

Do this in both success and cancel handlers.

---

## 🎨 New UI Appearance

### Before (Manual Time Picker):
```
┌─────────────────────────────┐
│ Select Time *               │
├─────────────────────────────┤
│ 🕐 Tap to select time    → │
└─────────────────────────────┘
```

### After (Time Slot Selector):
```
┌─────────────────────────────────────┐
│ Available Time Slots          ⏳    │
├─────────────────────────────────────┤
│ [09:00 AM] [09:30 AM] [10:00 AM]   │
│ [10:30 AM] [11:00 AM] [11:30 AM]   │
│ [02:00 PM] [02:30 PM] [03:00 PM]   │
│                                     │
│ Selected: ✓ 10:00 AM                │
└─────────────────────────────────────┘
```

---

## 🔍 How It Works

1. **User selects doctor** → Triggers slot fetching
2. **User selects date** → Fetches slots for that specific day
3. **System checks Firestore**:
   - Gets doctor's configured schedule for that day of week
   - Gets already booked appointments for that date
   - Calculates available slots (configured - booked)
4. **Displays chips** for each available slot
5. **User taps chip** → Slot is selected and highlighted
6. **Submit** → Saves the selected slot string to Firestore

---

## 📊 Firestore Integration

### Doctor Schedule Structure:
```javascript
doctors/{doctorId} {
  schedule: {
    Monday: {
      enabled: true,
      timeSlots: ['09:00 AM', '09:30 AM', '10:00 AM', ...]
    },
    Tuesday: {
      enabled: false,
      timeSlots: []
    }
  }
}
```

### Appointment Saved As:
```javascript
appointments/{appointmentId} {
  appointmentTime: "10:00 AM", // Time slot string
  appointmentDate: Timestamp(2026-03-30),
  doctorId: "...",
  ...
}
```

---

## ✅ Benefits

1. **No Double Booking**: Only shows truly available slots
2. **Hospital Control**: Hospitals set exact consultation times
3. **Professional**: Standardized time slots (30-min intervals)
4. **User-Friendly**: Simple tap-to-select interface
5. **Real-time Updates**: Slots update as they get booked

---

## 🐛 Troubleshooting

### "No time slots available"
- Check if doctor has schedule configured in Firestore
- Verify the selected day is enabled in schedule
- Ensure there are configured time slots for that day

### Slots not updating when changing date
- Verify `_fetchAvailableSlots()` is called after date selection
- Check that `_selectedDate` is properly set before fetching

### Selected slot becomes unavailable
- The code automatically clears `_selectedTimeSlot` if it's no longer in `_availableTimeSlots`
- This can happen if another user books the slot while you're selecting

---

## 🚀 Testing Steps

1. Open app → Patient module
2. Select a doctor who has schedule configured
3. Choose a future date
4. Verify time slots appear
5. Tap a slot → Should highlight in blue
6. Submit appointment
7. Try booking again for same date/time → Slot should be unavailable

---

## 📝 Notes

- Time slots are stored as strings (e.g., "10:00 AM")
- The system prevents booking already occupied slots
- Doctors can manage their schedules via the hospital module
- Slots automatically refresh when date or doctor changes

---

**Status**: Ready to implement  
**Estimated Time**: 15-20 minutes  
**Difficulty**: Intermediate  

Would you like me to help with any specific step?
