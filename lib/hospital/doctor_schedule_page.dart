import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DoctorSchedulePage extends StatefulWidget {
  final String doctorId;
  final String doctorName;

  const DoctorSchedulePage({
    super.key,
    required this.doctorId,
    required this.doctorName,
  });

  @override
  State<DoctorSchedulePage> createState() => _DoctorSchedulePageState();
}

class _DoctorSchedulePageState extends State<DoctorSchedulePage> {
  Map<String, dynamic> _scheduleData = {};
  bool _isLoading = true;
  bool _isSaving = false;

  // Default time slots
  final List<String> _defaultTimeSlots = [
    '09:00 AM', '09:30 AM', '10:00 AM', '10:30 AM',
    '11:00 AM', '11:30 AM', '12:00 PM', '12:30 PM',
    '02:00 PM', '02:30 PM', '03:00 PM', '03:30 PM',
    '04:00 PM', '04:30 PM', '05:00 PM', '05:30 PM',
  ];

  final List<String> _weekDays = [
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
          .collection('doctors')
          .doc(widget.doctorId)
          .get();

      if (doc.exists && mounted) {
        final data = doc.data() as Map<String, dynamic>;
        setState(() {
          _scheduleData = data['schedule'] ?? {};
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading schedule: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading schedule: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _saveSchedule() async {
    setState(() {
      _isSaving = true;
    });

    try {
      await FirebaseFirestore.instance
          .collection('doctors')
          .doc(widget.doctorId)
          .update({
        'schedule': _scheduleData,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white),
              const SizedBox(width: 12),
              const Text('Schedule saved successfully!'),
            ],
          ),
          backgroundColor: const Color(0xFF2563EB),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error, color: Colors.white),
              const SizedBox(width: 12),
              Text('Error saving schedule: ${e.toString()}'),
            ],
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  bool _isDayEnabled(String day) {
    return _scheduleData[day]?['enabled'] ?? false;
  }

  List<String> _getTimeSlotsForDay(String day) {
    return List<String>.from(_scheduleData[day]?['timeSlots'] ?? _defaultTimeSlots);
  }

  void _toggleDay(String day) {
    setState(() {
      if (_scheduleData[day] == null) {
        _scheduleData[day] = {
          'enabled': true,
          'timeSlots': _defaultTimeSlots,
        };
      } else {
        _scheduleData[day]['enabled'] = !(_scheduleData[day]['enabled'] ?? false);
      }
    });
  }

  void _removeTimeSlot(String day, String timeSlot) {
    setState(() {
      final slots = _getTimeSlotsForDay(day);
      slots.remove(timeSlot);
      _scheduleData[day]['timeSlots'] = slots;
    });
  }

  void _addTimeSlot(String day) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Time Slot'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: _defaultTimeSlots.map((slot) {
            final currentSlots = _getTimeSlotsForDay(day);
            final isAlreadyAdded = currentSlots.contains(slot);
            
            return ListTile(
              title: Text(slot),
              trailing: isAlreadyAdded
                  ? const Icon(Icons.check, color: Colors.green)
                  : null,
              onTap: isAlreadyAdded
                  ? null
                  : () {
                      setState(() {
                        currentSlots.add(slot);
                        currentSlots.sort();
                        _scheduleData[day]['timeSlots'] = currentSlots;
                      });
                      Navigator.pop(context);
                    },
            );
          }).toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Doctor Schedule',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1E293B),
              ),
            ),
            Text(
              widget.doctorName,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _weekDays.length,
                    itemBuilder: (context, index) {
                      final day = _weekDays[index];
                      final isEnabled = _isDayEnabled(day);
                      final timeSlots = _getTimeSlotsForDay(day);

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: 0,
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: isEnabled
                                ? const Color(0xFF2563EB).withOpacity(0.2)
                                : Colors.grey.shade200,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: isEnabled
                                              ? const Color(0xFF2563EB).withOpacity(0.1)
                                              : Colors.grey.shade100,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Icon(
                                          isEnabled
                                              ? Icons.calendar_today
                                              : Icons.event_busy,
                                          color: isEnabled
                                              ? const Color(0xFF2563EB)
                                              : Colors.grey,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Text(
                                        day,
                                        style: GoogleFonts.inter(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: isEnabled
                                              ? const Color(0xFF1E293B)
                                              : Colors.grey,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Switch(
                                    value: isEnabled,
                                    onChanged: (value) => _toggleDay(day),
                                    activeThumbColor: const Color(0xFF2563EB),
                                  ),
                                ],
                              ),
                              if (isEnabled) ...[
                                const SizedBox(height: 16),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    ...timeSlots.map((slot) {
                                      return Chip(
                                        label: Text(
                                          slot,
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        backgroundColor:
                                            const Color(0xFF2563EB).withOpacity(0.1),
                                        deleteIcon: const Icon(Icons.close, size: 16),
                                        onDeleted: () => _removeTimeSlot(day, slot),
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      );
                                    }),
                                    IconButton(
                                      icon: const Icon(Icons.add_circle_outline),
                                      color: const Color(0xFF2563EB),
                                      onPressed: () => _addTimeSlot(day),
                                      tooltip: 'Add Time Slot',
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    child: ElevatedButton.icon(
                      onPressed: _isSaving ? null : _saveSchedule,
                      icon: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Icon(Icons.save),
                      label: Text(_isSaving ? 'Saving...' : 'Save Schedule'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        minimumSize: const Size(double.infinity, 50),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

