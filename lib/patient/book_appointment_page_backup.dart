import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'custom_snackbar_util.dart';
import 'package:health_connect/core/notification_service.dart';

class BookAppointmentPage extends StatefulWidget {
  final String patientId;
  final String? preSelectedDoctorId;
  final String? preSelectedHospitalId;
  final String? preSelectedDoctorName;
  final String? preSelectedHospitalName;
  final String? preSelectedSpecialization;

  const BookAppointmentPage({
    super.key,
    required this.patientId,
    this.preSelectedDoctorId,
    this.preSelectedHospitalId,
    this.preSelectedDoctorName,
    this.preSelectedHospitalName,
    this.preSelectedSpecialization,
  });

  @override
  State<BookAppointmentPage> createState() => _BookAppointmentPageState();
}

class _BookAppointmentPageState extends State<BookAppointmentPage> {
  final _formKey = GlobalKey<FormState>();
  final _notesController = TextEditingController();

  String? _selectedHospitalId;
  String? _selectedDoctorId;
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;

  List<Map<String, dynamic>> _hospitals = [];
  List<Map<String, dynamic>> _doctors = [];
  
  bool _isLoadingHospitals = true;
  bool _isLoadingDoctors = false;
  bool _isSubmitting = false;
  bool _hasActiveSmartPlan = false;
  bool _isLoadingPlanCheck = true;

  // Mobile-friendly SnackBar helper
  void _showSnackBar({
    required String message,
    Color backgroundColor = Colors.red,
    IconData icon = Icons.error_outline,
    Duration duration = const Duration(seconds: 1),
  }) {
    // Check mounted first
    if (!mounted) return;
    
    // Use WidgetsBinding to post the SnackBar show after the current frame
    // This prevents issues with widget disposal during async operations
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      
      try {
        // Use custom snackbar for consistent professional look
        if (backgroundColor == Colors.green) {
          CustomSnackBarUtil.success(
            context: context,
            message: message,
            duration: duration,
          );
        } else if (backgroundColor == Colors.red || backgroundColor == Colors.redAccent) {
          CustomSnackBarUtil.error(
            context: context,
            message: message,
            duration: duration,
          );
        } else {
          CustomSnackBarUtil.show(
            context: context,
            message: message,
            isSuccess: true,
            duration: duration,
          );
        }
      } catch (e) {
        // Silently fail if widget is disposed
        print('SnackBar error (widget may be disposed): $e');
      }
    });
  }

  @override
  void initState() {
    super.initState();
    
    // 1. Initial Data Fetch
    _fetchHospitals();
    _checkSmartPlanStatus(); 
    
    // 2. Set IDs from constructor
    if (widget.preSelectedHospitalId != null) {
      _selectedHospitalId = widget.preSelectedHospitalId;
    }
    
    if (widget.preSelectedDoctorId != null) {
      _selectedDoctorId = widget.preSelectedDoctorId;
    }

    // 3. IMPORTANT: If we have a hospital ID, fetch doctors immediately
    // so the doctor selection becomes valid in the UI
    if (_selectedHospitalId != null) {
      _fetchDoctors(_selectedHospitalId!);
    }
  }

  // ==========================================================
  // ============== SMARTCARE PLAN VERIFICATION ==============
  // ==========================================================
  
  Future<void> _checkSmartPlanStatus() async {
    try {
      setState(() {
        _isLoadingPlanCheck = true;
      });
      
      final authUid = FirebaseAuth.instance.currentUser!.uid;

      // 1. Get the patientId from patient_users doc
      final patientDoc = await FirebaseFirestore.instance
          .collection('patient_users')
          .doc(authUid)
          .get();

      if (!patientDoc.exists) {
        setState(() {
          _hasActiveSmartPlan = false;
          _isLoadingPlanCheck = false;
        });
        return;
      }

      final String patientId = patientDoc['patientId'];

      // 2. Check patient_plans for an active plan
      final planSnapshot = await FirebaseFirestore.instance
          .collection('patient_plans')
          .where('patientId', isEqualTo: patientId)
          .where('status', isEqualTo: 'active')
          .get();

      setState(() {
        _hasActiveSmartPlan = planSnapshot.docs.isNotEmpty;
        _isLoadingPlanCheck = false;
      });
      
      print('SmartCare Plan Status: ${_hasActiveSmartPlan ? "ACTIVE" : "NOT ACTIVE"}');
    } catch (e) {
      print('Error checking SmartCare plan: $e');
      setState(() {
        _hasActiveSmartPlan = false;
        _isLoadingPlanCheck = false;
      });
    }
  }

  // ==========================================================
  // ============== SAVE APPOINTMENT TO FIRESTORE =============
  // ==========================================================
  
  Future<void> _saveAppointmentToFirestore({
    required bool isPaid,
    required String paymentMethod,
    required int? amount,
  }) async {
    try {
      // Get hospital data from 'accounts' collection
      print('Fetching hospital data...'); // Debug log
      final hospitalDoc = await FirebaseFirestore.instance
          .collection('accounts')
          .doc(_selectedHospitalId)
          .get();
      
      print('Hospital exists: ${hospitalDoc.exists}'); // Debug log
      
      // Get doctor data from 'doctors' collection
      print('Fetching doctor data...'); // Debug log
      final doctorDoc = await FirebaseFirestore.instance
          .collection('doctors')
          .doc(_selectedDoctorId)
          .get();

      print('Doctor exists: ${doctorDoc.exists}'); // Debug log

      if (!hospitalDoc.exists) {
        print('ERROR: Hospital not found!'); // Debug log
        throw Exception('Selected hospital not found');
      }
      if (!doctorDoc.exists) {
        print('ERROR: Doctor not found!'); // Debug log
        throw Exception('Selected doctor not found');
      }

      final hospitalData = hospitalDoc.data() as Map<String, dynamic>;
      final doctorData = doctorDoc.data() as Map<String, dynamic>;

      print('Hospital name: ${hospitalData['hospitalName']}'); // Debug log
      print('Doctor name: ${doctorData['name']}'); // Debug log

      // Format time before async operations
      final formattedTime = _selectedTime!.format(context);

      final appointmentData = {
        'patientId': widget.patientId,
        'doctorId': _selectedDoctorId,
        'doctorName': doctorData['name'] ?? 'Unknown Doctor',
        'specialization': doctorData['specialization'] ?? 'General Practice',
        'hospitalId': _selectedHospitalId,
        'hospitalName': hospitalData['hospitalName'] ?? 'Unknown Hospital',
        'appointmentDate': Timestamp.fromDate(_selectedDate!),
        'appointmentTime': formattedTime,
        'notes': _notesController.text.trim(),
        'status': 'scheduled',
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': FirebaseAuth.instance.currentUser!.uid,
        // Payment information
        'isPaid': isPaid,
        'paymentMethod': paymentMethod,
        'amount': amount,
      };

      print('Saving appointment to Firestore...'); // Debug log
      
      // Generate a unique appointment ID before saving
      final docRef = await FirebaseFirestore.instance
          .collection('appointments')
          .add(appointmentData);
      
      final appointmentId = docRef.id;
      print('Appointment saved successfully! ID: $appointmentId'); // Debug log

      // 🏥 ADD PATIENT TO HOSPITAL'S PATIENT LIST IF NOT ALREADY EXISTS
      await _addPatientToHospitalList(
        hospitalId: _selectedHospitalId!,
        hospitalName: hospitalData['hospitalName'] ?? 'Unknown Hospital',
      );

      // Schedule notification 1 hour before appointment
      try {
        // Parse the time to get hours and minutes
        final timeFormat = DateFormat('h:mm a');
        final timeOnly = timeFormat.parse(formattedTime);
        
        // Create appointment DateTime
        final appointmentDateTime = DateTime(
          _selectedDate!.year,
          _selectedDate!.month,
          _selectedDate!.day,
          timeOnly.hour,
          timeOnly.minute,
        );
        
        // Calculate reminder time (1 hour before)
        final reminderTime = appointmentDateTime.subtract(const Duration(hours: 1));
        
        // Only schedule if reminder time is in the future
        if (reminderTime.isAfter(DateTime.now())) {
          await NotificationService().scheduleAppointmentReminder(
            appointmentId: appointmentId,
            title: 'Appointment Reminder',
            body: 'You have an appointment with ${doctorData['name']} in 1 hour at ${hospitalData['hospitalName']}',
            scheduledTime: reminderTime,
          );
          print('Notification scheduled for: $reminderTime');
        } else {
          print('Appointment is too soon, skipping notification');
        }
      } catch (e) {
        print('Error scheduling notification: $e');
      }
    } catch (e) {
      print('Error in _saveAppointmentToFirestore: $e');
      rethrow; // Rethrow to be caught by calling method
    }
  }

  /// Adds patient to hospital's patient list if not already exists
  Future<void> _addPatientToHospitalList({
    required String hospitalId,
    required String hospitalName,
  }) async {
    try {
      final authUid = FirebaseAuth.instance.currentUser!.uid;
      
      // Get current patient data from patients collection
      final patientUserDoc = await FirebaseFirestore.instance
          .collection('patient_users')
          .where('authUid', isEqualTo: authUid)
          .limit(1)
          .get();

      if (patientUserDoc.docs.isEmpty) {
        print('Patient user document not found');
        return;
      }

      final patientUserData = patientUserDoc.docs.first.data();
      final patientDocId = patientUserData['patientId'] as String?;
      
      if (patientDocId == null) {
        print('Patient ID not found in patient_users');
        return;
      }

      // Get full patient data
      final patientDoc = await FirebaseFirestore.instance
          .collection('patients')
          .doc(patientDocId)
          .get();

      if (!patientDoc.exists) {
        print('Patient document not found');
        return;
      }

      final patientData = patientDoc.data() as Map<String, dynamic>;
      
      // Check if patient is already assigned to this hospital
      final existingHospitalId = patientData['hospitalId'];
      if (existingHospitalId == hospitalId) {
        print('Patient already assigned to this hospital');
        return;
      }

      // Update patient record with hospital assignment
      await patientDoc.reference.update({
        'hospitalId': hospitalId,
        'hospitalName': hospitalName,
        'updatedAt': Timestamp.now(),
      });

      // Also update admin_patients collection
      final adminPatientsQuery = await FirebaseFirestore.instance
          .collection('admin_patients')
          .where('patientId', isEqualTo: patientDocId)
          .limit(1)
          .get();

      if (adminPatientsQuery.docs.isNotEmpty) {
        await adminPatientsQuery.docs.first.reference.update({
          'hospitalId': hospitalId,
          'hospitalName': hospitalName,
          'updatedAt': Timestamp.now(),
        });
      }

      print('Patient added to hospital: $hospitalName');
    } catch (e) {
      print('Error adding patient to hospital list: $e');
      // Don't throw - this shouldn't break the appointment booking
    }
  }
  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _fetchHospitals() async {
    try {
      print('Fetching hospitals...'); // Debug log
      setState(() => _isLoadingHospitals = true);
      
      // Query hospitals from 'accounts' collection with approved status
      final snapshot = await FirebaseFirestore.instance
          .collection('accounts')
          .where('role', isEqualTo: 'hospital')
          .where('approved', isEqualTo: true)
          .get();

      print('Found ${snapshot.docs.length} hospitals'); // Debug log

      setState(() {
        _hospitals = snapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'id': doc.id,
            'name': data['hospitalName'] ?? 'Unknown Hospital',
            'location': data['address'] ?? data['district'] ?? '',
          };
        }).toList();
        
        _isLoadingHospitals = false;
      });
      
      // If hospital is pre-selected, fetch doctors for that hospital
      if (_selectedHospitalId != null) {
        _fetchDoctors(_selectedHospitalId!);
      }
    } catch (e) {
      print('Error fetching hospitals: $e'); // Debug log
      setState(() => _isLoadingHospitals = false);
      if (mounted) {
        _showSnackBar(
          message: 'Error loading hospitals: $e',
          backgroundColor: Colors.red,
          icon: Icons.error_outline,
          duration: const Duration(seconds: 3),
        );
      }
    }
  }

  Future<void> _fetchDoctors(String hospitalId) async {
    try {
      print('Fetching doctors for hospital: $hospitalId'); // Debug log
      setState(() => _isLoadingDoctors = true);
      
      final snapshot = await FirebaseFirestore.instance
          .collection('doctors')
          .where('hospitalId', isEqualTo: hospitalId)
          .where('status', isEqualTo: 'active')
          .get();

      print('Found ${snapshot.docs.length} doctors'); // Debug log
      
      // Debug: Print all doctor IDs and names
      for (var doc in snapshot.docs) {
        final data = doc.data();
        print('Doctor ID: ${doc.id}, Name: ${data['name']}, Status: ${data['status']}, HospitalID: ${data['hospitalId']}');
      }

      setState(() {
        _doctors = snapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'id': doc.id,
            'name': data['name'] ?? 'Unknown Doctor',
            'specialization': data['specialization'] ?? 'General Practice',
          };
        }).toList();
        
        print('Loaded ${_doctors.length} doctors into dropdown'); // Debug log
        
        // FIX: Only reset _selectedDoctorId if the current selection 
        // isn't found in the new hospital's doctor list.
        // This prevents the "preSelected" doctor from being cleared.
        bool doctorStillExists = _doctors.any((d) => d['id'] == _selectedDoctorId);
        if (!doctorStillExists) {
          _selectedDoctorId = null; 
        }
        
        _isLoadingDoctors = false;
      });
    } catch (e) {
      print('Error fetching doctors: $e'); // Debug log
      setState(() => _isLoadingDoctors = false);
      if (mounted) {
        _showSnackBar(
          message: 'Error loading doctors: $e',
          backgroundColor: Colors.red,
          icon: Icons.error_outline,
          duration: const Duration(seconds: 3),
        );
      }
    }
  }

  void _showDoctorSelectionDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.medical_services_rounded, color: Colors.green.shade700),
            const SizedBox(width: 8),
            const Text('Select Doctor', style: TextStyle(fontSize: 20),),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${_doctors.length} available',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.green.shade800,
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: _doctors.length,
            itemBuilder: (context, index) {
              final doctor = _doctors[index];
              final isSelected = _selectedDoctorId == doctor['id'];
              
              return Card(
                elevation: isSelected ? 2 : 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(
                    color: isSelected ? const Color(0xFF2563EB) : Colors.grey.shade200,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                margin: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _selectedDoctorId = doctor['id'] as String;
                    });
                    Navigator.pop(context);
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.person_rounded,
                            color: isSelected ? const Color(0xFF2563EB) : Colors.grey.shade600,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                doctor['name'] as String,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                  color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF1E293B),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                doctor['specialization'] as String,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isSelected)
                          Icon(
                            Icons.check_circle,
                            color: const Color(0xFF2563EB),
                            size: 24,
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          if (_selectedDoctorId != null)
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
              ),
              child: const Text('Done'),
            ),
        ],
      ),
    );
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF2563EB),
              onPrimary: Colors.white,
              surface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _selectTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF2563EB),
              onPrimary: Colors.white,
              surface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedTime = picked;
      });
    }
  }

  Future<void> _bookAppointment() async {
    if (!_formKey.currentState!.validate()) return;

    // Additional null checks to prevent crashes
    if (_selectedHospitalId == null || _selectedHospitalId!.isEmpty) {
      _showSnackBar(
        message: 'Please select a hospital',
        backgroundColor: Colors.red,
        icon: Icons.info_outline,
        duration: const Duration(seconds: 2),
      );
      return;
    }

    if (_selectedDoctorId == null || _selectedDoctorId!.isEmpty) {
      _showSnackBar(
        message: 'Please select a doctor',
        backgroundColor: Colors.red,
        icon: Icons.info_outline,
        duration: const Duration(seconds: 2),
      );
      return;
    }

    if (_selectedDate == null) {
      _showSnackBar(
        message: 'Please select date',
        backgroundColor: Colors.red,
        icon: Icons.info_outline,
        duration: const Duration(seconds: 2),
      );
      return;
    }

    if (_selectedTime == null) {
      _showSnackBar(
        message: 'Please select time',
        backgroundColor: Colors.red,
        icon: Icons.info_outline,
        duration: const Duration(seconds: 2),
      );
      return;
    }

    try {
      print('Starting appointment booking...'); // Debug log
      print('Hospital ID: $_selectedHospitalId'); // Debug log
      print('Doctor ID: $_selectedDoctorId'); // Debug log
      print('Date: $_selectedDate, Time: $_selectedTime'); // Debug log
      print('SmartCare Plan Active: $_hasActiveSmartPlan'); // Debug log
      
      setState(() => _isSubmitting = true);

      // 🎁 SMARTCARE PLAN CHECK - Skip payment if user has active plan
      if (_hasActiveSmartPlan) {
        // User has active SmartCare plan - book for FREE
        await _saveAppointmentToFirestore(
          isPaid: true,
          paymentMethod: 'SmartCare Plan',
          amount: 0,
        );
        
        // Show success message and reset without checking mounted here
        // (the methods themselves check mounted)
        _showSnackBar(
          message: '🎉 SmartCare Plan active! Appointment booked for free!',
          backgroundColor: Colors.green,
          icon: Icons.stars_rounded,
          duration: const Duration(seconds: 3),
        );
        
        // Reset form
        if (_formKey.currentState != null) {
          _formKey.currentState!.reset();
        }
        
        if (mounted) {
          setState(() {
            _selectedHospitalId = null;
            _selectedDoctorId = null;
            _selectedDate = null;
            _selectedTime = null;
            _doctors = [];
            _isSubmitting = false;
          });
        }
        
        // Navigate back with a small delay to allow snackbar to show
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            Navigator.pop(context);
          }
        });
        
        return;
      }

      // 💳 NO PLAN - Proceed with regular payment flow
      // For now, we'll save directly (you can integrate Razorpay here later)
      await _saveAppointmentToFirestore(
        isPaid: false,
        paymentMethod: 'pending',
        amount: null,
      );

      _showSnackBar(
        message: 'Appointment booked successfully! (Payment pending)',
        backgroundColor: Colors.orange,
        icon: Icons.payment,
        duration: const Duration(seconds: 2),
      );
      
      // Reset form
      if (_formKey.currentState != null) {
        _formKey.currentState!.reset();
      }
      
      if (mounted) {
        setState(() {
          _selectedHospitalId = null;
          _selectedDoctorId = null;
          _selectedDate = null;
          _selectedTime = null;
          _doctors = [];
          _isSubmitting = false;
        });
      }
      
      // Navigate back with a small delay
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          Navigator.pop(context);
        }
      });
    } catch (e) {
      print('Error booking appointment: $e'); // Debug log
      
      if (!mounted) return;
      
      String errorMessage = 'Error booking appointment';
      
      // Provide specific error messages
      if (e.toString().contains('hospital not found')) {
        errorMessage = 'Selected hospital not found';
      } else if (e.toString().contains('doctor not found')) {
        errorMessage = 'Selected doctor not found';
      } else if (e.toString().contains('PERMISSION_DENIED')) {
        errorMessage = 'Permission denied. Please check Firestore rules.';
      } else if (e.toString().contains('network')) {
        errorMessage = 'Network error. Please check your connection.';
      } else {
        errorMessage = 'Error: ${e.toString()}';
      }
      
      _showSnackBar(
        message: errorMessage,
        backgroundColor: Colors.red,
        icon: Icons.error_outline,
        duration: const Duration(seconds: 4),
      );
      
      setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Book Appointment'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Card
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFFDBEAFE),
                          const Color(0xFFBFDBFE),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.medical_services_rounded,
                            size: 32,
                            color: Color(0xFF2563EB),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "New Appointment",
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1E3A8A),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "Book consultation with doctor",
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Hospital Selection
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.business_rounded, 
                                size: 20, 
                                color: Colors.purple.shade700),
                            const SizedBox(width: 8),
                            const Text(
                              "Select Hospital *",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        
                        // Show pre-selected hospital info if available
                        if (widget.preSelectedHospitalName != null)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.green.shade200),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.check_circle, color: Colors.green.shade700, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Pre-selected Hospital',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      Text(
                                        widget.preSelectedHospitalName!,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF1E293B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (_isLoadingHospitals)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: CircularProgressIndicator(),
                            ),
                          )
                        else if (_hospitals.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.amber.shade200),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.info_outline, 
                                    color: Colors.amber.shade700),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'No verified hospitals available',
                                    style: TextStyle(
                                      color: Colors.amber.shade900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          DropdownButtonFormField<String>(
                            initialValue: _selectedHospitalId,
                            decoration: InputDecoration(
                              hintText: 'Choose a hospital',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                            ),
                            selectedItemBuilder: (context) {
                              return _hospitals.map((hospital) {
                                return Text(
                                  hospital['name'] as String,
                                  style: const TextStyle(fontSize: 14),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                );
                              }).toList();
                            },
                            items: _hospitals.map((hospital) {
                              return DropdownMenuItem(
                                value: hospital['id'] as String,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      hospital['name'] as String,
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                    if (hospital['location'].toString().isNotEmpty)
                                      Text(
                                        hospital['location'] as String,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            }).toList(),
                            onChanged: (value) {
                              setState(() {
                                _selectedHospitalId = value;
                              });
                              if (value != null) {
                                _fetchDoctors(value);
                              }
                            },
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please select a hospital';
                              }
                              return null;
                            },
                          ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Doctor Selection
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.medical_services_rounded, 
                                size: 20, 
                                color: Colors.green.shade700),
                            const SizedBox(width: 8),
                            const Text(
                              "Select Doctor *",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        
                        // Show pre-selected doctor info if available
                        if (widget.preSelectedDoctorName != null)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.blue.shade200),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.person_add, color: Colors.blue.shade700, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Pre-selected Doctor',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      Text(
                                        'Dr. ${widget.preSelectedDoctorName!}',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF1E293B),
                                        ),
                                      ),
                                      if (widget.preSelectedSpecialization != null && widget.preSelectedSpecialization!.isNotEmpty)
                                        Text(
                                          widget.preSelectedSpecialization!,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade600,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (_isLoadingDoctors)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: CircularProgressIndicator(),
                            ),
                          )
                        else if (_doctors.isEmpty && _selectedHospitalId != null)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.blue.shade200),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.info_outline, 
                                        color: Colors.blue.shade700),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'No doctors available at this hospital',
                                        style: TextStyle(
                                          color: Colors.blue.shade900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Please add doctors from the hospital dashboard',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (_selectedHospitalId == null)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Please select a hospital first',
                              style: TextStyle(
                                color: Colors.grey.shade600,
                              ),
                            ),
                          )
                        else
                          InkWell(
                            onTap: () => _showDoctorSelectionDialog(),
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: Colors.grey.shade300,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _selectedDoctorId != null
                                          ? _doctors.firstWhere(
                                              (d) => d['id'] == _selectedDoctorId,
                                              orElse: () => {'name': 'Select Doctor'},
                                            )['name'] as String
                                          : 'Select a doctor',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: _selectedDoctorId != null
                                            ? const Color(0xFF1E293B)
                                            : Colors.grey.shade600,
                                        fontWeight: _selectedDoctorId != null
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.arrow_drop_down,
                                    color: Colors.grey.shade600,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Date Selection
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.calendar_today_rounded, 
                                size: 20, 
                                color: Colors.orange.shade700),
                            const SizedBox(width: 8),
                            const Text(
                              "Select Date *",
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
                          onTap: () => _selectDate(context),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: _selectedDate == null 
                                  ? Colors.grey.shade50 
                                  : const Color(0xFFDBEAFE),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _selectedDate == null 
                                    ? Colors.grey.shade300 
                                    : const Color(0xFF2563EB),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.event,
                                  color: _selectedDate == null 
                                      ? Colors.grey 
                                      : const Color(0xFF2563EB),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    _selectedDate == null
                                        ? 'Tap to select date'
                                        : DateFormat('EEEE, MMMM dd, yyyy')
                                            .format(_selectedDate!),
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: _selectedDate == null
                                          ? Colors.grey
                                          : const Color(0xFF1E3A8A),
                                      fontWeight: _selectedDate == null
                                          ? FontWeight.normal
                                          : FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.arrow_forward_ios,
                                  size: 16,
                                  color: _selectedDate == null
                                      ? Colors.grey
                                      : const Color(0xFF2563EB),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Time Selection
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.access_time_rounded, 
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
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: _selectedTime == null 
                                  ? Colors.grey.shade50 
                                  : const Color(0xFFDBEAFE),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _selectedTime == null 
                                    ? Colors.grey.shade300 
                                    : const Color(0xFF2563EB),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.schedule,
                                  color: _selectedTime == null 
                                      ? Colors.grey 
                                      : const Color(0xFF2563EB),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    _selectedTime == null
                                        ? 'Tap to select time'
                                        : _selectedTime!.format(context),
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: _selectedTime == null
                                          ? Colors.grey
                                          : const Color(0xFF1E3A8A),
                                      fontWeight: _selectedTime == null
                                          ? FontWeight.normal
                                          : FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.arrow_forward_ios,
                                  size: 16,
                                  color: _selectedTime == null
                                      ? Colors.grey
                                      : const Color(0xFF2563EB),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Notes Field (Optional)
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.note_alt_rounded, 
                                size: 20, 
                                color: Colors.purple.shade700),
                            const SizedBox(width: 8),
                            const Text(
                              "Additional Notes",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                "Optional",
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        
                        TextFormField(
                          controller: _notesController,
                          maxLines: 3,
                          decoration: InputDecoration(
                            hintText: 'Any specific symptoms or concerns...',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // SmartCare Plan Status Badge
                FutureBuilder<bool>(
                  future: Future.value(_hasActiveSmartPlan), // Use cached value
                  builder: (context, snapshot) {
                    if (_isLoadingPlanCheck) {
                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              "Checking SmartCare Plan...",
                              style: TextStyle(color: Colors.grey, fontSize: 13),
                            ),
                          ],
                        ),
                      );
                    }
                    
                    if (snapshot.hasData && snapshot.data == true) {
                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.stars_rounded, color: Colors.green, size: 24),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    "SmartCare Plan Active",
                                    style: TextStyle(
                                      color: Colors.green,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const Text(
                                    "₹0 Appointment Fee - Free booking!",
                                    style: TextStyle(
                                      color: Colors.green,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    return const SizedBox.shrink(); // Show nothing if no plan
                  },
                ),

                // Submit Button
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _bookAppointment,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.check_circle_rounded),
                              const SizedBox(width: 8),
                              const Text(
                                "Book Appointment",
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
