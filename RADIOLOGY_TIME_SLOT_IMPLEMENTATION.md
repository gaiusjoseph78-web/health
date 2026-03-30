# Radiology Time Slot Integration Guide

## Summary of Changes Made

### ✅ Patient Module (Mobile) - COMPLETED

**File:** `lib/patient/radiology_booking_page.dart`

**What's Done:**
1. Added SmartCare Plan checking functionality
2. Added time slot fetching logic from hospital's `radiologySchedule`
3. SmartCare-aware slot display:
   - **With Active Plan**: Shows ALL configured time slots
   - **Without Plan**: Shows only available (unbooked) slots

**What Needs UI Update:**
Replace the `_buildTimeSelector()` and `_selectTime()` methods with a time slot chip selector similar to appointments.

**Required Changes:**
```dart
// Replace _buildTimeSelector() with this:
Widget _buildTimeSlotSelector() {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        hasActiveSmartPlan ? 'Select Any Time Slot' : 'Select Available Time Slot',
        style: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF1E293B),
        ),
      ),
      const SizedBox(height: 8),
      
      if (hasActiveSmartPlan)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF7C3AED).withOpacity(0.15),
                const Color(0xFF8B5CF6).withOpacity(0.15),
              ],
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF7C3AED).withOpacity(0.3)),
          ),
          child: Row(
            children: [
              Icon(Icons.stars_rounded, color: const Color(0xFF7C3AED), size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '🎉 SmartCare Plan Active! All time slots are FREE',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: const Color(0xFF7C3AED),
                  ),
                ),
              ),
            ],
          ),
        ),
      
      const SizedBox(height: 12),
      
      if (isLoadingTimeSlots)
        const Center(child: CircularProgressIndicator())
      else if (availableTimeSlots.isEmpty)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.orange.shade50,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.orange.shade200),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline, color: Colors.orange.shade700, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'No time slots available for this date. Please select another date or hospital.',
                  style: GoogleFonts.inter(fontSize: 12, color: Colors.orange.shade800),
                ),
              ),
            ],
          ),
        )
      else
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: availableTimeSlots.map((slot) {
            final isSelected = selectedTimeSlot == slot;
            return GestureDetector(
              onTap: () => setState(() => selectedTimeSlot = slot),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected 
                      ? hasActiveSmartPlan 
                          ? const Color(0xFF7C3AED) 
                          : const Color(0xFF0D719C)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected 
                        ? hasActiveSmartPlan 
                            ? const Color(0xFF7C3AED) 
                            : const Color(0xFF0D719C)
                        : Colors.grey.shade300,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: (hasActiveSmartPlan 
                                    ? const Color(0xFF7C3AED) 
                                    : const Color(0xFF0D719C))
                                .withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  slot,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected ? Colors.white : const Color(0xFF1E293B),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
    ],
  );
}
```

**Update Date Selection Trigger:**
When date or hospital changes, call `_fetchAvailableTimeSlots()`:
```dart
Future<void> _selectDate() async {
  final picked = await showDatePicker(...);
  if (picked != null) {
    setState(() {
      selectedDate = picked;
      selectedTimeSlot = null; // Reset selection
    });
    _fetchAvailableTimeSlots(); // Fetch new slots
  }
}
```

**Update Booking Validation:**
Change line 717 from:
```dart
selectedTime != null
```
To:
```dart
selectedTimeSlot != null
```

**Update Time Storage:**
Change lines 735-736 from:
```dart
'time': '${selectedTime!.hour.toString().padLeft(2, '0')}:${selectedTime!.minute.toString().padLeft(2, '0')}',
```
To:
```dart
'time': selectedTimeSlot!,
```

---

## 🏥 Hospital Module - Configuration Page

### Create New File: `lib/hospital/hospital_radiology_schedule_page.dart`

This page allows hospitals to configure radiology time slots per day.

```dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

class HospitalRadiologySchedulePage extends StatefulWidget {
  final String hospitalId;
  
  const HospitalRadiologySchedulePage({
    super.key,
    required this.hospitalId,
  });
  
  @override
  State<HospitalRadiologySchedulePage> createState() => _HospitalRadiologySchedulePageState();
}

class _HospitalRadiologySchedulePageState extends State<HospitalRadiologySchedulePage> {
  Map<String, dynamic> scheduleData = {};
  bool isLoading = true;
  bool isSaving = false;
  
  final List<String> daysOfWeek = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
  ];
  
  @override
  void initState() {
    super.initState();
    _loadSchedule();
  }
  
  Future<void> _loadSchedule() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('accounts')
          .doc(widget.hospitalId)
          .get();
      
      if (mounted) {
        setState(() {
          scheduleData = doc.data()?['radiologySchedule'] ?? {};
          isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading radiology schedule: $e');
      setState(() => isLoading = false);
    }
  }
  
  Future<void> _saveSchedule() async {
    setState(() => isSaving = true);
    
    try {
      await FirebaseFirestore.instance
          .collection('accounts')
          .doc(widget.hospitalId)
          .update({
            'radiologySchedule': scheduleData,
            'updatedAt': FieldValue.serverTimestamp(),
          });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Radiology schedule saved successfully'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving schedule: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }
  
  Widget _buildDaySchedule(String dayName) {
    final dayData = scheduleData[dayName] as Map<String, dynamic>? ?? {};
    final isEnabled = dayData['enabled'] ?? false;
    final timeSlots = List<String>.from(dayData['timeSlots'] ?? []);
    
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  dayName,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E293B),
                  ),
                ),
                Switch(
                  value: isEnabled,
                  onChanged: (value) {
                    setState(() {
                      scheduleData[dayName] = {
                        ...dayData,
                        'enabled': value,
                      };
                    });
                  },
                  activeColor: const Color(0xFF0D719C),
                ),
              ],
            ),
            
            if (isEnabled) ...[
              const SizedBox(height: 12),
              Text(
                'Time Slots',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 8),
              
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ...timeSlots.map((slot) => Chip(
                    label: Text(slot),
                    deleteIcon: const Icon(Icons.close, size: 18),
                    onDeleted: () {
                      setState(() {
                        timeSlots.remove(slot);
                        scheduleData[dayName]['timeSlots'] = timeSlots;
                      });
                    },
                    backgroundColor: const Color(0xFF0D719C).withOpacity(0.1),
                    labelStyle: const TextStyle(color: Color(0xFF0D719C)),
                  )),
                  
                  IconButton(
                    onPressed: () => _addTimeSlot(dayName),
                    icon: const Icon(Icons.add_circle, color: Color(0xFF0D719C)),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
  
  Future<void> _addTimeSlot(String dayName) async {
    final timeController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Time Slot'),
        content: TextField(
          controller: timeController,
          placeholderText: 'e.g., 09:00 AM',
          keyboardType: TextInputType.datetime,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              if (timeController.text.isNotEmpty) {
                setState(() {
                  final dayData = scheduleData[dayName] as Map<String, dynamic>? ?? {};
                  final timeSlots = List<String>.from(dayData['timeSlots'] ?? []);
                  timeSlots.add(timeController.text.trim());
                  scheduleData[dayName] = {
                    ...dayData,
                    'timeSlots': timeSlots,
                  };
                });
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D719C),
            ),
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Radiology Schedule',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        centerTitle: true,
        actions: [
          if (isSaving)
            const Center(
              child: Padding(
                padding: EdgeInsets.only(right: 16),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.save, color: Color(0xFF0D719C)),
              onPressed: _saveSchedule,
            ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D719C).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF0D719C).withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, color: Color(0xFF0D719C)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Configure time slots for each day. Patients will only be able to book during these times.',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: const Color(0xFF0D719C),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 20),
                
                ...daysOfWeek.map((day) => _buildDaySchedule(day)),
              ],
            ),
    );
  }
}
```

---

## 📋 Hospital Module - Assignment Page Updates

### Update: `lib/hospital/hospital_radiology_assignment_page.dart`

Add time slot display in the booking details card. Find the booking card widget and add:

```dart
// Add this inside the booking details section
if (booking['time'] != null)
  Row(
    children: [
      Icon(Icons.access_time, size: 16, color: Colors.grey.shade600),
      const SizedBox(width: 6),
      Text(
        booking['time'],
        style: TextStyle(
          fontSize: 13,
          color: Colors.grey.shade700,
          fontWeight: FontWeight.w500,
        ),
      ),
    ],
  ),
```

---

## 🔧 Firestore Structure

Hospitals need to store radiology schedules like this:

```javascript
accounts/{hospitalId}
{
  hospitalName: "City Hospital",
  // ... other fields
  radiologySchedule: {
    Monday: {
      enabled: true,
      timeSlots: ["09:00 AM", "10:00 AM", "11:00 AM", "02:00 PM", "03:00 PM"]
    },
    Tuesday: {
      enabled: true,
      timeSlots: ["09:00 AM", "10:00 AM", "11:00 AM"]
    },
    Wednesday: {
      enabled: false,
      timeSlots: []
    },
    // ... etc for all days
  }
}
```

---

## ✅ Testing Checklist

1. **Patient Side:**
   - [ ] Select scan type and hospital
   - [ ] Select date → time slots load automatically
   - [ ] See SmartCare badge if plan active
   - [ ] Can only select from shown time slots
   - [ ] Booking saves with correct time slot string

2. **Hospital Side:**
   - [ ] Configure radiology schedule per day
   - [ ] Enable/disable days
   - [ ] Add/remove time slots
   - [ ] Save schedule successfully
   - [ ] See booked time slots in assignment page

3. **SmartCare Integration:**
   - [ ] Active plan shows ALL slots (purple theme)
   - [ ] No plan shows only available slots (blue theme)
   - [ ] Plan expiration reverts to restricted mode

---

## 🎨 Theme Colors

- **Radiology Primary**: `#0D719C` (Teal/Blue)
- **SmartCare Purple**: `#7C3AED`
- **Success Green**: `#059669`
- **Warning Orange**: `Colors.orange`
- **Error Red**: `Colors.red`

---

## 📝 Notes

- Time slots are stored as strings (e.g., "09:00 AM")
- SmartCare plan logic mirrors appointment booking
- Hospitals must configure `radiologySchedule` field
- Booking validation requires both date AND time slot
- Consider adding timezone handling if needed

