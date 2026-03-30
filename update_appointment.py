import re

# Read the file
with open(r'lib\patient\book_appointment_page.dart', 'r', encoding='utf-8') as f:
    content = f.read()

print("Original file length:", len(content))

# 1. Add import for time_slot_selector.dart
content = content.replace(
    "import 'package:health_connect/core/notification_service.dart';",
    "import 'package:health_connect/core/notification_service.dart';\nimport 'time_slot_selector.dart'; // Added time slot selector"
)
print("✓ Import added")

# 2. Replace state variables
content = content.replace(
    """String? _selectedHospitalId;
  String? _selectedDoctorId;
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;""",
    """String? _selectedHospitalId;
  String? _selectedDoctorId;
  DateTime? _selectedDate;
  String? _selectedTimeSlot; // Changed from TimeOfDay to String for time slots
  List<String> _availableTimeSlots = []; // Available slots for selected date
  bool _isLoadingSlots = false;"""
)
print("✓ State variables updated")

# 3. Update validation
content = content.replace(
    'if (_selectedTime == null) {',
    'if (_selectedTimeSlot == null) {'
)
content = content.replace(
    'message: "Please select a time",',
    'message: "Please select a time slot",'
)
print("✓ Validation updated")

# 4. Update appointment saving
content = content.replace(
    """// Format time before async operations
      final formattedTime = _selectedTime!.format(context);""",
    """// Use selected time slot directly"""
)
content = content.replace(
    "'appointmentTime': formattedTime,",
    "'appointmentTime': _selectedTimeSlot, // Store the time slot string"
)
print("✓ Appointment saving updated")

# 5. Reset handlers
content = content.replace(
    "_selectedTime = null;",
    "_selectedTimeSlot = null;\n      _availableTimeSlots = [];"
)
print("✓ Reset handlers updated")

# Write back
with open(r'lib\patient\book_appointment_page.dart', 'w', encoding='utf-8') as f:
    f.write(content)

print("\n✅ All updates completed!")
print("File updated: lib\\patient\\book_appointment_page.dart")
