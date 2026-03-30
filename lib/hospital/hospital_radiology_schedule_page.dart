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
            content: const Text('✓ Radiology schedule saved successfully'),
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
            content: Text('✗ Error saving schedule: $e'),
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
                  activeThumbColor: const Color(0xFF0D719C),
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
                    label: Text(slot, style: const TextStyle(fontSize: 12)),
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
                    tooltip: 'Add time slot',
                  ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 16, color: Colors.grey.shade600),
                    const SizedBox(width: 8),
                    Text(
                      'Enable this day to configure time slots',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
  
  Future<void> _addTimeSlot(String dayName) async {
    final timeController = TextEditingController(text: '');
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: const Text('Add Time Slot'),
        content: TextField(
          controller: timeController,
          decoration: InputDecoration(
            hintText: 'e.g., 09:00 AM or 09:00',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            prefixIcon: const Icon(Icons.access_time),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              if (timeController.text.trim().isNotEmpty) {
                setState(() {
                  final dayData = scheduleData[dayName] as Map<String, dynamic>? ?? {};
                  final timeSlots = List<String>.from(dayData['timeSlots'] ?? []);
                  timeSlots.add(timeController.text.trim());
                  scheduleData[dayName] = {
                    ...dayData,
                    'timeSlots': timeSlots,
                  };
                });
                
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Added time slot: ${timeController.text.trim()}'),
                    backgroundColor: const Color(0xFF0D719C),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D719C),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
              tooltip: 'Save Schedule',
            ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Info Banner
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
                          'Configure time slots for each day. Patients will only be able to book during these configured times.',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: const Color(0xFF0D719C),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 24),
                
                // Section Title
                Text(
                  'Weekly Schedule',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E293B),
                  ),
                ),
                
                const SizedBox(height: 16),
                
                // Days of Week
                ...daysOfWeek.map((day) => _buildDaySchedule(day)),
                
                const SizedBox(height: 32),
                
                // Save Button
                ElevatedButton.icon(
                  onPressed: _saveSchedule,
                  icon: const Icon(Icons.save),
                  label: const Text('Save Schedule Configuration'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D719C),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    minimumSize: const Size(double.infinity, 56),
                  ),
                ),
                
                const SizedBox(height: 16),
                
                // SmartCare Info
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF7C3AED).withOpacity(0.1),
                        const Color(0xFF8B5CF6).withOpacity(0.1),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF7C3AED).withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.stars_rounded, color: const Color(0xFF7C3AED), size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'SmartCare Plan holders can book ALL configured time slots',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: const Color(0xFF7C3AED),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

