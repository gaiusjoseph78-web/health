import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';

class RadiologyBookingPage extends StatefulWidget {
  final String patientId;

  const RadiologyBookingPage({super.key, required this.patientId});

  @override
  State<RadiologyBookingPage> createState() => _RadiologyBookingPageState();
}

class _RadiologyBookingPageState extends State<RadiologyBookingPage> {
  final _formKey = GlobalKey<FormState>();
  String? selectedScanType;
  String? selectedBodyPart;
  String? selectedHospitalId;
  String? selectedHospitalName;
  DateTime? selectedDate;
  String? selectedTimeSlot; // Changed from TimeOfDay to String for time slots
  String? notes;
  bool isLoading = false;
  List<Map<String, dynamic>> hospitalsWithScans = [];
  List<String> availableTimeSlots = [];
  bool isLoadingTimeSlots = false;
  bool hasActiveSmartPlan = false;
  bool isCheckingPlan = false;

  @override
  void initState() {
    super.initState();
    _checkSmartCarePlan();
  }

  Future<void> _checkSmartCarePlan() async {
    try {
      final planSnapshot = await FirebaseFirestore.instance
          .collection('patient_plans')
          .where('patientId', isEqualTo: widget.patientId)
          .where('status', isEqualTo: 'active')
          .where('expiresAt', isGreaterThan: Timestamp.now())
          .limit(1)
          .get();

      setState(() {
        hasActiveSmartPlan = planSnapshot.docs.isNotEmpty;
        isCheckingPlan = false;
      });

      print('Radiology SmartCare Plan Status: ${hasActiveSmartPlan ? "ACTIVE" : "NOT ACTIVE"}');
    } catch (e) {
      print('Error checking SmartCare plan: $e');
      setState(() {
        hasActiveSmartPlan = false;
        isCheckingPlan = false;
      });
    }
  }

  Future<void> _fetchAvailableTimeSlots() async {
    if (selectedDate == null || selectedHospitalId == null) return;

    setState(() => isLoadingTimeSlots = true);

    try {
      // Get hospital's radiology schedule
      final hospitalDoc = await FirebaseFirestore.instance
          .collection('accounts')
          .doc(selectedHospitalId)
          .get();

      if (!hospitalDoc.exists) {
        setState(() => isLoadingTimeSlots = false);
        return;
      }

      final hospitalData = hospitalDoc.data() as Map<String, dynamic>;
      final radiologySchedule = hospitalData['radiologySchedule'] as Map<String, dynamic>?;

      if (radiologySchedule == null) {
        setState(() => isLoadingTimeSlots = false);
        return;
      }

      // Get day name
      final String dayName = [
        'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
      ][selectedDate!.weekday - 1];

      final daySchedule = radiologySchedule[dayName] as Map<String, dynamic>?;

      if (daySchedule == null || !(daySchedule['enabled'] ?? false)) {
        setState(() {
          availableTimeSlots = [];
          isLoadingTimeSlots = false;
        });
        return;
      }

      // Get configured time slots
      final configuredSlots = List<String>.from(daySchedule['timeSlots'] ?? []);

      if (configuredSlots.isEmpty) {
        setState(() {
          availableTimeSlots = [];
          isLoadingTimeSlots = false;
        });
        return;
      }

      // If SmartCare plan is active, show ALL slots
      if (hasActiveSmartPlan) {
        setState(() {
          availableTimeSlots = configuredSlots;
          isLoadingTimeSlots = false;
        });
        return;
      }

      // Otherwise, filter out already booked slots
      final bookedAppointments = await FirebaseFirestore.instance
          .collection('radiology_appointments')
          .where('hospitalId', isEqualTo: selectedHospitalId)
          .where('date', isEqualTo: Timestamp.fromDate(DateTime(
            selectedDate!.year,
            selectedDate!.month,
            selectedDate!.day,
          )))
          .where('status', whereIn: ['pending', 'confirmed', 'completed'])
          .get();

      final bookedTimes = bookedAppointments.docs
          .map((doc) => doc.data()['time'] as String)
          .toSet();

      List<String> availableSlots = configuredSlots
          .where((slot) => !bookedTimes.contains(slot))
          .toList();

      // If date is today, filter out past time slots
      final now = DateTime.now();
      final isToday = selectedDate!.year == now.year && 
                      selectedDate!.month == now.month && 
                      selectedDate!.day == now.day;
      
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
            print('Error parsing radiology time slot "$slot": $e');
            return false; // Invalid format, exclude
          }
        }).toList();
      }

      setState(() {
        availableTimeSlots = availableSlots;
        isLoadingTimeSlots = false;
      });
    } catch (e) {
      print('Error fetching radiology time slots: $e');
      setState(() {
        availableTimeSlots = [];
        isLoadingTimeSlots = false;
      });
    }
  }

  @override
  void dispose() {
    // Clean up any pending operations
    super.dispose();
  }

  Future<void> _fetchHospitalsWithScan(String scanType) async {
    print('🔍 DEBUG: Searching for scan type: $scanType');
    try {
      // Check if still mounted before first setState
      if (!mounted) return;
      
      setState(() {
        isLoading = true;
      });

      // First, test query: Get ALL hospitals to see what data structure they have
      final testSnapshot = await FirebaseFirestore.instance
          .collection('accounts')
          .where('role', isEqualTo: 'hospital')
          .get();

      print('📊 DEBUG: Total hospitals found: ${testSnapshot.docs.length}');
      for (var doc in testSnapshot.docs) {
        final data = doc.data();
        print(
          '🏥 Hospital: ${data['hospitalName'] ?? data['name'] ?? 'Unknown'}, '
          'availableScans: ${data['availableScans']}, '
          'status: ${data['status']}',
        );
      }

      // Actual query with role filter
      final snapshot = await FirebaseFirestore.instance
          .collection('accounts')
          .where('role', isEqualTo: 'hospital')
          .where('availableScans', arrayContains: scanType)
          .where('status', isEqualTo: 'active')
          .get();

      print(
        '✅ DEBUG: Found ${snapshot.docs.length} hospitals with scan type: $scanType',
      );

      // Check if still mounted before updating state
      if (!mounted) return;
      
      setState(() {
        hospitalsWithScans = snapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'id': doc.id,
            'name': data['hospitalName'] ?? data['name'] ?? 'Unknown Hospital',
            'location': data['location'] ?? data['address'] ?? '',
          };
        }).toList();

        // Reset hospital selection if current selection is not in the list
        if (selectedHospitalId != null) {
          final isValid = hospitalsWithScans.any(
            (h) => h['id'] == selectedHospitalId,
          );
          if (!isValid) {
            selectedHospitalId = null;
            selectedHospitalName = null;
          }
        }

        isLoading = false;
      });
    } catch (e) {
      print('❌ Error fetching hospitals: $e');
      // Check if still mounted before showing error state
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // Comprehensive radiology scan types
  final List<Map<String, dynamic>> scanTypes = [
    {'name': 'X-Ray', 'icon': Icons.image, 'color': Color(0xFF2196F3)},
    {'name': 'CT Scan', 'icon': Icons.blur_on, 'color': Color(0xFF9C27B0)},
    {
      'name': 'MRI Scan',
      'icon': Icons.center_focus_strong,
      'color': Color(0xFF2563EB),
    },
    {'name': 'Ultrasound', 'icon': Icons.waves, 'color': Color(0xFFFF9800)},
    {
      'name': 'Mammography',
      'icon': Icons.water_drop,
      'color': Color(0xFFE91E63),
    },
    {
      'name': 'Bone Density',
      'icon': Icons.accessibility_new,
      'color': Color(0xFF00BCD4),
    },
    {
      'name': 'PET Scan',
      'icon': Icons.brightness_high,
      'color': Color(0xFF3F51B5),
    },
    {'name': 'Fluoroscopy', 'icon': Icons.videocam, 'color': Color(0xFF795548)},
  ];

  // Body parts for scans
  final List<Map<String, dynamic>> bodyParts = [
    {'name': 'Head/Brain', 'icon': Icons.psychology},
    {'name': 'Neck/Cervical', 'icon': Icons.accessibility},
    {'name': 'Chest/Thorax', 'icon': Icons.favorite},
    {'name': 'Abdomen', 'icon': Icons.rectangle},
    {'name': 'Pelvis', 'icon': Icons.square},
    {'name': 'Spine', 'icon': Icons.trending_up},
    {'name': 'Upper Limb', 'icon': Icons.back_hand},
    {'name': 'Lower Limb', 'icon': Icons.directions_walk},
    {'name': 'Joint', 'icon': Icons.circle},
    {'name': 'Full Body', 'icon': Icons.accessibility_new},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Book Radiology Scan',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Info Banner
            _buildInfoBanner(),

            const SizedBox(height: 16),

            // Booking Form
            Padding(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Select Scan Type
                    _buildSectionTitle('Select Scan Type'),
                    const SizedBox(height: 12),
                    _buildScanTypeGrid(),

                    const SizedBox(height: 24),

                    // Select Body Part
                    if (selectedScanType != null) ...[
                      _buildSectionTitle('Select Body Part'),
                      const SizedBox(height: 12),
                      _buildBodyPartDropdown(),

                      const SizedBox(height: 24),

                      // Select Hospital
                      _buildSectionTitle('Select Hospital'),
                      const SizedBox(height: 8),
                      _buildHospitalSelector(),

                      const SizedBox(height: 24),

                      // Date Selection
                      _buildSectionTitle('Select Date'),
                      const SizedBox(height: 12),
                      _buildDateSelector(),

                      const SizedBox(height: 24),

                      // Time Selection
                      _buildSectionTitle('Select Time Slot'),
                      const SizedBox(height: 12),
                      _buildTimeSlotSelector(),

                      const SizedBox(height: 24),

                      // Additional Notes
                      _buildSectionTitle('Additional Notes (Optional)'),
                      const SizedBox(height: 12),
                      _buildNotesField(),

                      const SizedBox(height: 32),

                      // Book Button
                      _buildBookButton(),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoBanner() {
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF0D719C).withOpacity(0.1),
            const Color(0xFF0D719C).withOpacity(0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: const Color(0xFF0D719C).withOpacity(0.2),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF0D719C).withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.medical_information_outlined,
              color: Color(0xFF0D719C),
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Radiology Services',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0D719C),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Advanced imaging services with expert radiologists',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: Color(0xFF1E293B),
      ),
    );
  }

  Widget _buildScanTypeGrid() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 2.5,
      ),
      itemCount: scanTypes.length,
      itemBuilder: (context, index) {
        final scan = scanTypes[index];
        final isSelected = selectedScanType == scan['name'];

        return InkWell(
          onTap: () {
            setState(() {
              selectedScanType = scan['name'];
              selectedHospitalId = null; // Reset hospital when scan changes
              selectedHospitalName = null;
              hospitalsWithScans = []; // Clear previous hospitals
            });
            // Fetch hospitals that offer this scan type
            _fetchHospitalsWithScan(scan['name']);
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            decoration: BoxDecoration(
              color: isSelected
                  ? (scan['color'] as Color).withOpacity(0.1)
                  : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected
                    ? scan['color'] as Color
                    : Colors.grey.shade300,
                width: isSelected ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: (scan['color'] as Color).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    scan['icon'] as IconData,
                    color: scan['color'] as Color,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    scan['name'] as String,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.w500,
                      color: isSelected
                          ? scan['color'] as Color
                          : const Color(0xFF1E293B),
                    ),
                  ),
                ),
                if (isSelected)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Icon(
                      Icons.check_circle,
                      color: scan['color'] as Color,
                      size: 20,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBodyPartDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selectedBodyPart,
          hint: const Text('Choose body part'),
          isExpanded: true,
          dropdownColor: Colors.white,
          menuMaxHeight: 400,
          borderRadius: BorderRadius.circular(16),
          icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFF0D719C)),
          items: bodyParts.map((part) {
            return DropdownMenuItem(
              value: part['name'] as String,
              child: Row(
                children: [
                  Icon(
                    part['icon'] as IconData,
                    size: 20,
                    color: const Color(0xFF0D719C),
                  ),
                  const SizedBox(width: 8),
                  Text(part['name'] as String),
                ],
              ),
            );
          }).toList(),
          onChanged: (value) {
            setState(() {
              selectedBodyPart = value;
            });
          },
        ),
      ),
    );
  }

  Widget _buildHospitalSelector() {
    if (isLoading && selectedScanType != null && hospitalsWithScans.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text('Finding hospitals...'),
          ],
        ),
      );
    }

    if (hospitalsWithScans.isEmpty && selectedScanType != null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.orange.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.orange.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.info_outline, color: Colors.orange, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'No hospitals offer $selectedScanType in your area yet.',
                style: TextStyle(fontSize: 13, color: Colors.orange.shade700),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selectedHospitalId,
          hint: const Text('Choose hospital'),
          isExpanded: true,
          dropdownColor: Colors.white,
          menuMaxHeight: 400,
          borderRadius: BorderRadius.circular(16),
          icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFF0D719C)),
          items: hospitalsWithScans.map((hospital) {
            return DropdownMenuItem(
              value: hospital['id'] as String,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      hospital['name'] as String,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: (value) {
            setState(() {
              selectedHospitalId = value;
              selectedHospitalName = hospitalsWithScans.firstWhere(
                (h) => h['id'] == value,
              )['name'];
            });
          },
        ),
      ),
    );
  }

  Widget _buildDateSelector() {
    return InkWell(
      onTap: _selectDate,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today, color: Color(0xFF0D719C)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                selectedDate != null
                    ? DateFormat('EEEE, MMMM d, yyyy').format(selectedDate!)
                    : 'Choose date',
                style: TextStyle(
                  fontSize: 15,
                  color: selectedDate != null
                      ? const Color(0xFF1E293B)
                      : Colors.grey.shade600,
                ),
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Colors.grey.shade400,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeSlotSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // SmartCare Plan Badge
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
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF7C3AED).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(Icons.stars_rounded, color: Color(0xFF7C3AED), size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '🎉 SmartCare Plan Active!',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF7C3AED),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'You can select any time slot - all are FREE!',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: const Color(0xFF7C3AED).withOpacity(0.9),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

        const SizedBox(height: 12),

        // Title
        Text(
          hasActiveSmartPlan ? 'Select Any Time Slot' : 'Select Available Time Slot',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF1E293B),
          ),
        ),
        const SizedBox(height: 8),

        // Loading or Slots
        if (isLoadingTimeSlots)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          )
        else if (availableTimeSlots.isEmpty && selectedDate != null && selectedHospitalId != null)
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
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.orange.shade800,
                    ),
                  ),
                ),
              ],
            ),
          )
        else if (availableTimeSlots.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.blue.shade200),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: Colors.blue, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Select a date and hospital first to see available time slots.',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.blue.shade800,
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

  Widget _buildNotesField() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: TextField(
        maxLines: 3,
        maxLength: 200,
        onChanged: (value) {
          notes = value;
        },
        decoration: InputDecoration(
          hintText: 'Any specific instructions or symptoms...',
          hintStyle: TextStyle(color: Colors.grey.shade600),
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }

  Widget _buildBookButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: isLoading ? null : _bookAppointment,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF0D719C),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 2,
        ),
        child: isLoading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : const Text(
                'Book Appointment',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
      ),
    );
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );

    if (picked != null && picked != selectedDate) {
      setState(() {
        selectedDate = picked;
        selectedTimeSlot = null; // Reset time slot selection
        availableTimeSlots = []; // Clear existing slots
      });
      // Fetch time slots for the new date
      _fetchAvailableTimeSlots();
    }
  }

  Future<void> _bookAppointment() async {
    if (_formKey.currentState!.validate() &&
        selectedScanType != null &&
        selectedBodyPart != null &&
        selectedHospitalId != null &&
        selectedDate != null &&
        selectedTimeSlot != null) {
      setState(() {
        isLoading = true;
      });

      try {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid == null) throw Exception('User not authenticated');

        // Create appointment document with hospital assignment
        await FirebaseFirestore.instance.collection('radiology_appointments').add({
          'patientId': widget.patientId,
          'userId': uid,
          'scanType': selectedScanType,
          'bodyPart': selectedBodyPart,
          'hospitalId': selectedHospitalId,
          'hospitalName': selectedHospitalName,
          'date': Timestamp.fromDate(selectedDate!),
          'time': selectedTimeSlot!,
          'notes': notes ?? '',
          'status': 'pending',
          'createdAt': FieldValue.serverTimestamp(),
          'appointmentType': 'radiology',
        });

        if (!mounted) return;

        // Show success dialog
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Row(
              children: [
                Icon(Icons.check_circle, color: Color(0xFF0D719C), size: 28),
                SizedBox(width: 12),
                Text('Booking Confirmed!',style: TextStyle(fontSize: 16)),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Your radiology scan has been booked successfully.'),
                const SizedBox(height: 16),
                _buildDetailRow('Scan Type', selectedScanType!),
                _buildDetailRow('Body Part', selectedBodyPart!),
                _buildDetailRow('Hospital', selectedHospitalName!),
                _buildDetailRow(
                  'Date',
                  DateFormat('EEE, MMM d, yyyy').format(selectedDate!),
                ),
                _buildDetailRow('Time Slot', selectedTimeSlot!),
                if (notes != null && notes!.isNotEmpty)
                  _buildDetailRow('Notes', notes!),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).pop(true); // Return to previous screen
                },
                child: const Text(
                  'Done',
                  style: TextStyle(color: Color(0xFF0D719C)),
                ),
              ),
            ],
          ),
        );
      } catch (e) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Booking failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      } finally {
        if (mounted) {
          setState(() {
            isLoading = false;
          });
        }
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill in all required fields'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 14))),
        ],
      ),
    );
  }
}
