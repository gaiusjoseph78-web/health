import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class TimeSlotSelector extends StatelessWidget {
  final String? selectedSlot;
  final List<String> availableSlots;
  final bool isLoading;
  final Function(String) onSlotSelected;

  const TimeSlotSelector({
    super.key,
    required this.selectedSlot,
    required this.availableSlots,
    required this.isLoading,
    required this.onSlotSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Available Time Slots',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1E293B),
              ),
            ),
            if (isLoading)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (availableSlots.isEmpty && !isLoading)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orange.shade200),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: Colors.orange.shade700, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'No time slots available for this date. Please select another date or contact the doctor.',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.orange.shade800,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: availableSlots.map((slot) {
              final isSelected = selectedSlot == slot;
              return GestureDetector(
                onTap: () => onSlotSelected(slot),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFF2563EB)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFF2563EB)
                          : Colors.grey.shade300,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: const Color(0xFF2563EB).withOpacity(0.3),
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
                      color: isSelected
                          ? Colors.white
                          : const Color(0xFF1E293B),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}

/// Fetch available time slots for a doctor on a specific date
Future<List<String>> fetchAvailableTimeSlots({
  required String doctorId,
  required DateTime date,
}) async {
  try {
    // Get doctor's schedule
    final doc = await FirebaseFirestore.instance
        .collection('doctors')
        .doc(doctorId)
        .get();

    if (!doc.exists) return [];

    final doctorData = doc.data() as Map<String, dynamic>;
    final schedule = doctorData['schedule'] as Map<String, dynamic>?;

    if (schedule == null) return [];

    // Get day name (e.g., "Monday")
    final dayName = _getDayOfWeek(date);
    final daySchedule = schedule[dayName] as Map<String, dynamic>?;

    if (daySchedule == null || !(daySchedule['enabled'] ?? false)) {
      return []; // Doctor not available on this day
    }

    // Get configured time slots for this day
    final configuredSlots = List<String>.from(daySchedule['timeSlots'] ?? []);
    
    if (configuredSlots.isEmpty) return [];

    // Get already booked appointments for this date
    final bookedAppointments = await FirebaseFirestore.instance
        .collection('appointments')
        .where('doctorId', isEqualTo: doctorId)
        .where('appointmentDate', isEqualTo: Timestamp.fromDate(DateTime(
          date.year,
          date.month,
          date.day,
        )))
        .where('status', whereIn: ['scheduled', 'confirmed', 'completed'])
        .get();

    // Extract booked times
    final bookedTimes = bookedAppointments.docs
        .map((doc) => doc.data()['appointmentTime'] as String)
        .toSet();

    // Filter out booked slots
    List<String> availableSlots = configuredSlots
        .where((slot) => !bookedTimes.contains(slot))
        .toList();

    // If date is today, filter out past time slots
    final now = DateTime.now();
    final isToday = date.year == now.year && 
                    date.month == now.month && 
                    date.day == now.day;
    
    if (isToday) {
      final currentHour = now.hour;
      final currentMinute = now.minute;
      
      availableSlots = availableSlots.where((slot) {
        // Parse time slot (format: "HH:MM AM/PM" or "HH:MM PM/AM")
        try {
          // Remove any extra spaces and normalize
          final normalizedSlot = slot.trim().toUpperCase();
          
          // Extract hour, minute, and period (AM/PM)
          final timePattern = RegExp(r'(\d{1,2}):(\d{2})\s*(AM|PM)', caseSensitive: false);
          final match = timePattern.firstMatch(normalizedSlot);
          
          if (match == null) return false; // Invalid format, exclude
          
          int hour = int.parse(match.group(1)!);
          final minute = int.parse(match.group(2)!);
          final period = match.group(3)!.toUpperCase();
          
          // Convert to 24-hour format
          if (period == 'PM' && hour != 12) {
            hour += 12;
          } else if (period == 'AM' && hour == 12) {
            hour = 0;
          }
          
          // Compare with current time
          if (hour < currentHour) {
            return false; // Past hour
          } else if (hour == currentHour) {
            return minute > currentMinute; // Same hour, check minutes
          }
          return true; // Future time
        } catch (e) {
          print('Error parsing time slot "$slot": $e');
          return false; // Invalid format, exclude
        }
      }).toList();
    }

    return availableSlots;
  } catch (e) {
    print('Error fetching time slots: $e');
    return [];
  }
}

String _getDayOfWeek(DateTime date) {
  const days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday'
  ];
  // DateTime.weekday returns 1 for Monday, 7 for Sunday
  return days[date.weekday - 1];
}
