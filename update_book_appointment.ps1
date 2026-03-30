# PowerShell Script to Update Book Appointment Page
# This script adds time slot selection functionality

$filePath = "lib\patient\book_appointment_page.dart"
$content = Get-Content $filePath -Raw

# 1. Add import for time_slot_selector.dart
$content = $content.Replace(
    "import 'package:health_connect/core/notification_service.dart';",
    "import 'package:health_connect/core/notification_service.dart';
import 'time_slot_selector.dart'; // Added time slot selector"
)

# 2. Replace state variables
$content = $content.Replace(
    "String? _selectedHospitalId;
  String? _selectedDoctorId;
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;",
    "String? _selectedHospitalId;
  String? _selectedDoctorId;
  DateTime? _selectedDate;
  String? _selectedTimeSlot; // Changed from TimeOfDay to String for time slots
  List<String> _availableTimeSlots = []; // Available slots for selected date
  bool _isLoadingSlots = false;"
)

# 3. Add fetchAvailableSlots method after initState
$fetchSlotsMethod = @"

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
      print('Error fetching slots: \$e');
      setState(() {
        _isLoadingSlots = false;
        _availableTimeSlots = [];
      });
    }
  }
"@

# Find position after initState and add the method
$initStateIndex = $content.IndexOf("void initState() {");
if ($initStateIndex -gt 0) {
    $closingBraceIndex = $content.IndexOf("}", $initStateIndex);
    $insertPosition = $closingBraceIndex + 1;
    $content = $content.Insert($insertPosition, $fetchSlotsMethod);
}

# Save intermediate result
Set-Content $filePath $content -NoNewline
Write-Host "Step 1-3 completed: Import and variables updated"

# Reload content
$content = Get-Content $filePath -Raw

# 4. Update _selectDate to trigger slot fetching
$oldSelectDate = @'
if (picked != null) {
    setState(() {
      _selectedDate = picked;
    });
  }
'@

$newSelectDate = @'
if (picked != null) {
    setState(() {
      _selectedDate = picked;
      _selectedTimeSlot = null; // Clear time slot when date changes
    });
    
    // Fetch available slots for the new date
    await _fetchAvailableSlots();
  }
'@

$content = $content.Replace($oldSelectDate, $newSelectDate)

# Save again
Set-Content $filePath $content -NoNewline
Write-Host "Step 4 completed: Date selection updated"

# Reload
$content = Get-Content $filePath -Raw

# 5. Replace time picker UI with TimeSlotSelector widget
# Find and replace the time selection section
$timePickerPattern = @"
const SizedBox(height: 24),
                        // Select Time
                        Row(
                          children: [
                            Icon(Icons.schedule,
                                size: 20, 
                                color: Colors.teal.shade700),
                            const SizedBox(width: 8),
                            const Text(
                              "Select Time *",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        
                        InkWell(
                          onTap: () => _selectTime(context),
"@

$timeSlotReplacement = @"
const SizedBox(height: 24),
                        // Time Slot Selector
                        Row(
                          children: [
                            Icon(Icons.schedule,
                                size: 20, 
                                color: Colors.teal.shade700),
                            const SizedBox(width: 8),
                            const Text(
                              "Available Time Slots *",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        
                        // Time Slot Selector Widget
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
                        
                        @""@

$content = $content.Replace($timePickerPattern, $timeSlotReplacement)

# Save
Set-Content $filePath $content -NoNewline
Write-Host "Step 5 completed: Time slot selector UI added"

# Reload
$content = Get-Content $filePath -Raw

# 6. Update validation
$content = $content.Replace(
    'if (_selectedTime == null) {',
    'if (_selectedTimeSlot == null) {'
)

$content = $content.Replace(
    'message: "Please select a time",',
    'message: "Please select a time slot",'
)

Write-Host "Step 6 completed: Validation updated"

# Reload
$content = Get-Content $filePath -Raw

# 7. Update appointment data saving
$content = $content.Replace(
    "// Format time before async operations
      final formattedTime = _selectedTime!.format(context);",
    "// Use selected time slot directly"
)

$content = $content.Replace(
    "'appointmentTime': formattedTime,",
    "'appointmentTime': _selectedTimeSlot, // Store the time slot string"
)

Write-Host "Step 7 completed: Appointment saving updated"

# Reload
$content = Get-Content $filePath -Raw

# 8. Reset success handler
$content = $content.Replace(
    "_selectedTime = null;",
    "_selectedTimeSlot = null;
      _availableTimeSlots = [];"
)

Write-Host "Step 8 completed: Success handler updated"

# Final save
Set-Content $filePath $content -NoNewline
Write-Host "`n✅ All updates completed successfully!"
Write-Host "File updated: $filePath"
