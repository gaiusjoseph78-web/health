import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // 📳 Required for Haptics
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart'; // Razorpay
import 'custom_snackbar_util.dart';
import 'my_appointments_page.dart'; 
import 'package:health_connect/core/notification_service.dart';
import 'time_slot_selector.dart';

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
  String? _selectedTimeSlot;
  List<String> _availableTimeSlots = [];

  bool _isLoadingHospitals = true;
  bool _isLoadingDoctors = false;
  bool _isLoadingSlots = false;
  bool _isSubmitting = false;
  bool _hasActiveSmartPlan = false;
  bool _isLoadingPlanCheck = true;
  
  // Payment & Fee related
  late Razorpay _razorpay;
  int _consultationFee = 0;
  bool _isLoadingFee = false;
  Map<String, dynamic>? _pendingAppointmentData;

  List<Map<String, dynamic>> _hospitals = [];
  List<Map<String, dynamic>> _doctors = [];
  Position? _userPosition;

  @override
  void initState() {
    super.initState();
    _initializeRazorpay();
    _initializeData();
  }

  @override
  void dispose() {
    _notesController.dispose();
    _razorpay.clear(); // Dispose Razorpay
    super.dispose();
  }

  void _initializeRazorpay() {
    _razorpay = Razorpay();
    
    // Event listeners
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
  }

  // Payment Success Handler
  void _handlePaymentSuccess(PaymentSuccessResponse response) async {
    try {
      if (_pendingAppointmentData != null) {
        // Update appointment with payment details
        _pendingAppointmentData!['isPaid'] = true;
        _pendingAppointmentData!['paymentMethod'] = 'Razorpay';
        _pendingAppointmentData!['paymentId'] = response.paymentId;
        
        // Save appointment to Firestore
        await FirebaseFirestore.instance.collection('appointments').add(_pendingAppointmentData!);
        
        if (mounted) {
          _showSuccessDialog();
        }
      }
    } catch (e) {
      if (mounted) CustomSnackBarUtil.error(context: context, message: "Error saving appointment: $e");
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // Payment Error Handler
  void _handlePaymentError(PaymentFailureResponse response) {
    setState(() => _isSubmitting = false);
    CustomSnackBarUtil.error(
      context: context, 
      message: "Payment Failed: ${response.message ?? 'Unknown error'}",
    );
  }

  // External Wallet Handler (GPay/Paytm)
  void _handleExternalWallet(ExternalWalletResponse response) async {
    // Treat as successful payment with external wallet name
    final mockResponse = PaymentSuccessResponse(
      response.walletName ?? 'external',
      null,
      null,
      null,
    );
    _handlePaymentSuccess(mockResponse);
  }

  // Fetch consultation fee for selected doctor
  Future<void> _fetchConsultationFee() async {
    if (_selectedDoctorId == null) return;
    
    try {
      setState(() => _isLoadingFee = true);
      
      final doc = await FirebaseFirestore.instance
          .collection('doctors')
          .doc(_selectedDoctorId)
          .get();
      
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        final feeValue = int.tryParse(data['consultationFee']?.toString() ?? '0') ?? 0;
        
        print('✅ Consultation fee fetched for doctor $_selectedDoctorId: ₹$feeValue');
        
        setState(() {
          _consultationFee = feeValue;
        });
        
        if (feeValue == 0) {
          print('⚠️ WARNING: Doctor has no consultation fee set!');
        }
      } else {
        print('❌ Doctor document does not exist for ID: $_selectedDoctorId');
      }
    } catch (e) {
      print('❌ Error fetching consultation fee: $e');
    } finally {
      if (mounted) setState(() => _isLoadingFee = false);
    }
  }

  // Open Razorpay Payment
  void _openRazorpayPayment() {
    if (_consultationFee <= 0) {
      CustomSnackBarUtil.error(
        context: context, 
        message: "Consultation fee not set for this doctor. Please contact support.",
      );
      return;
    }
    
    // Convert to paisa (1 INR = 100 Paisa)
    final amountInPaisa = _consultationFee * 100;
    
    var options = {
      'key': 'rzp_test_SULfbNdHWVOWaa', // Razorpay Test Key
      'amount': amountInPaisa,
      'name': 'Health Connect',
      'description': 'Doctor Consultation Fee',
      'retry': {'enabled': true, 'max_count': 1},
      'prefill': {
        'contact': '', // Will be filled from user profile if available
        'email': '',
      },
      'external': {
        'wallets': ['paytm', 'gpay'],
      },
    };

    try {
      _razorpay.open(options);
    } catch (e) {
      CustomSnackBarUtil.error(context: context, message: "Payment error: $e");
      setState(() => _isSubmitting = false);
    }
  }

  Future<void> _initializeData() async {
    await _getUserLocation();
    await _fetchHospitals();
    await _checkSmartPlanStatus();

    if (widget.preSelectedHospitalId != null) {
      _selectedHospitalId = widget.preSelectedHospitalId;
      await _fetchDoctors(_selectedHospitalId!);
    }
    if (widget.preSelectedDoctorId != null) {
      _selectedDoctorId = widget.preSelectedDoctorId;
      // Fetch the consultation fee for pre-selected doctor
      await _fetchConsultationFee();
    }
    if (mounted) setState(() {});
  }

  Future<void> _checkSmartPlanStatus() async {
    try {
      setState(() => _isLoadingPlanCheck = true);
      
      // Query for active Smart Care Plans that haven't expired
      final planSnapshot = await FirebaseFirestore.instance
          .collection('patient_plans')
          .where('patientId', isEqualTo: widget.patientId)
          .where('status', isEqualTo: 'active')
          .where('expiresAt', isGreaterThan: Timestamp.now()) // Only consider non-expired plans
          .limit(1)
          .get();

      if (mounted) {
        setState(() {
          _hasActiveSmartPlan = planSnapshot.docs.isNotEmpty;
          _isLoadingPlanCheck = false;
        });
        
        print('✅ SmartCare Plan Check: ${_hasActiveSmartPlan ? "ACTIVE - FREE APPOINTMENT" : "NOT ACTIVE - PAYMENT REQUIRED"}');
        if (_hasActiveSmartPlan) {
          final planData = planSnapshot.docs.first.data();
          final expiresAt = (planData['expiresAt'] as Timestamp).toDate();
          print('📅 Plan expires at: $expiresAt');
        }
      }
    } catch (e) {
      print('❌ Error checking SmartCare plan: $e');
      if (mounted) setState(() => _isLoadingPlanCheck = false);
    }
  }

  Future<void> _getUserLocation() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        _userPosition = await Geolocator.getCurrentPosition();
      }
    } catch (e) {
      debugPrint("Location error: $e");
    }
  }

  Future<void> _fetchHospitals() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('accounts')
          .where('role', isEqualTo: 'hospital')
          .where('approved', isEqualTo: true)
          .get();

      setState(() {
        _hospitals = snapshot.docs.map((doc) {
          final data = doc.data();
          final GeoPoint? loc = data['location'] as GeoPoint?;
          String distStr = "";
          if (_userPosition != null && loc != null) {
            double d = Geolocator.distanceBetween(_userPosition!.latitude,
                    _userPosition!.longitude, loc.latitude, loc.longitude) / 1000;
            distStr = "${d.toStringAsFixed(1)} km";
          }
          return {
            'id': doc.id,
            'name': data['hospitalName'] ?? 'Hospital',
            'address': data['address'] ?? 'Address unknown',
            'location': loc,
            'distance': distStr,
          };
        }).toList();
        _isLoadingHospitals = false;
      });
    } catch (e) {
      setState(() => _isLoadingHospitals = false);
    }
  }

  Future<void> _openGoogleMaps(GeoPoint location) async {
    final String urlString = "http://maps.google.com/maps?q=${location.latitude},${location.longitude}";
    final Uri url = Uri.parse(urlString);
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _fetchDoctors(String hId) async {
    setState(() => _isLoadingDoctors = true);
    final snap = await FirebaseFirestore.instance
        .collection('doctors')
        .where('hospitalId', isEqualTo: hId)
        .where('status', isEqualTo: 'active')
        .get();
    setState(() {
      _doctors = snap.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
      _isLoadingDoctors = false;
    });
  }

  Future<void> _fetchAvailableSlots() async {
    if (_selectedDoctorId == null || _selectedDate == null) return;
    setState(() => _isLoadingSlots = true);
    final slots = await fetchAvailableTimeSlots(doctorId: _selectedDoctorId!, date: _selectedDate!);
    setState(() {
      _availableTimeSlots = slots;
      _isLoadingSlots = false;
    });
  }

  Future<void> _bookAppointment() async {
    if (_selectedDoctorId == null || _selectedHospitalId == null || _selectedTimeSlot == null || _selectedDate == null) {
      CustomSnackBarUtil.error(context: context, message: 'Please complete all selections');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final doctorData = _doctors.firstWhere((d) => d['id'] == _selectedDoctorId);
      final hospitalData = _hospitals.firstWhere((h) => h['id'] == _selectedHospitalId);

      // Prepare appointment data
      final appointmentData = {
        'patientId': widget.patientId,
        'doctorId': _selectedDoctorId,
        'doctorName': doctorData['name'],
        'hospitalId': _selectedHospitalId,
        'hospitalName': hospitalData['name'],
        'specialization': doctorData['specialization'] ?? '',
        'appointmentDate': Timestamp.fromDate(_selectedDate!),
        'appointmentTime': _selectedTimeSlot,
        'status': 'scheduled',
        'createdAt': FieldValue.serverTimestamp(),
        'notes': _notesController.text.trim(),
        'consultationFee': _consultationFee,
      };

      // Check if user has active Smart Care Plan
      if (_hasActiveSmartPlan) {
        // Free appointment - save directly
        appointmentData['isPaid'] = true;
        appointmentData['paymentMethod'] = 'SmartCare Plan';
        appointmentData['amountPaid'] = 0;
        
        await FirebaseFirestore.instance.collection('appointments').add(appointmentData);
        
        if (mounted) {
          _showSuccessDialog();
        }
      } else {
        // No Smart Plan - proceed to payment
        _pendingAppointmentData = appointmentData;
        _openRazorpayPayment();
      }
    } catch (e) {
      if (mounted) CustomSnackBarUtil.error(context: context, message: "Failed: $e");
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              const _FaceIDAnimatedTick(), // 🍎 Apple Style Animation with Haptics
              const SizedBox(height: 25),
              const Text("Confirmed!", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              const Text(
                "Your appointment has been successfully scheduled.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 14),
              ),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2196F3), // Changed to match app blue theme
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.pop(context);
                    Navigator.push(context, MaterialPageRoute(builder: (context) => MyAppointmentsPage(patientId: widget.patientId)));
                  },
                  child: const Text("View My Appointments", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
              TextButton(
                onPressed: () { Navigator.pop(context); Navigator.pop(context); },
                child: const Text("Go Back", style: TextStyle(color: Colors.grey)),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA), // Matches PatientHomePage
      appBar: AppBar(
        title: const Text("Book Appointment", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: const Color(0xFF2196F3), // Changed to match app blue theme
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              _buildHospitalCard(),
              const SizedBox(height: 16),
              _buildDoctorCard(),
              const SizedBox(height: 16),
              _buildDateTimeCard(),
              const SizedBox(height: 16),
              if (!_isLoadingPlanCheck && _hasActiveSmartPlan) _buildSmartPlanBadge(),
              _buildConsultationFeeCard(), // NEW: Show fee
              _buildNotesCard(),
              const SizedBox(height: 24),
              _buildSubmitButton(),
            ],
          ),
        ),
      ),
    );
  }

  // UI Components remain as defined in previous steps...
  Widget _buildSmartPlanBadge() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.green.shade50,
            Colors.white,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.green.shade300, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.green.shade100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.stars_rounded, color: Colors.green, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "🎉 SmartCare Plan Active!",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'All consultations are FREE until your plan expires',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.green.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  InputDecoration _curvedDropdownDecoration() {
    return InputDecoration(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.grey.shade300)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFF2196F3), width: 2)), // Changed to blue
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    );
  }

  Widget _buildHospitalCard() {
    final selected = _hospitals.cast<Map<String, dynamic>?>().firstWhere(
        (h) => h?['id'] == _selectedHospitalId, orElse: () => null);

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Select Hospital", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 8),
            _isLoadingHospitals
                ? const LinearProgressIndicator()
                : DropdownButtonFormField<String>(
                    initialValue: _selectedHospitalId,
                    isExpanded: true,
                    // 🎨 Premium curved corners for the dropdown menu list
                    borderRadius: BorderRadius.circular(20),
                    dropdownColor: Colors.white,
                    elevation: 8,
                    decoration: _curvedDropdownDecoration().copyWith(
                      suffixIcon: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey.shade600),
                    ),
                    style: const TextStyle(
                      fontSize: 15,
                      color: Color(0xFF1E293B),
                      fontWeight: FontWeight.w600, // Bold text in dropdown list
                    ),
                    items: _hospitals.map((h) => DropdownMenuItem(
                      value: h['id'] as String, 
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8.0), // 💡 Extra polish for spacing
                        child: Text(h['name'], style: const TextStyle(fontWeight: FontWeight.w600)), // Bold hospital name
                      ),
                    )).toList(),
                    onChanged: (val) {
                      setState(() { _selectedHospitalId = val; _selectedDoctorId = null; _availableTimeSlots = []; });
                      if (val != null) _fetchDoctors(val);
                    },
                  ),
            if (selected != null && selected['location'] != null) ...[
              const SizedBox(height: 12),
              _buildLocationBox(selected),
            ]
          ],
        ),
      ),
    );
  }

  Widget _buildLocationBox(Map<String, dynamic> hospital) {
    return InkWell(
      onTap: () => _openGoogleMaps(hospital['location']),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFDBEAFE).withOpacity(0.5), // Changed to light blue
          borderRadius: BorderRadius.circular(12), 
          border: Border.all(color: const Color(0xFF2196F3).withOpacity(0.2)), // Changed to blue
        ),
        child: Row(
          children: [
            const Icon(Icons.location_on, color: Colors.red, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(hospital['address'], style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                  if (hospital['distance'].isNotEmpty)
                    Text("${hospital['distance']} away", style: const TextStyle(fontSize: 11, color: Color(0xFF2196F3), fontWeight: FontWeight.bold)), // Changed to blue
                ],
              ),
            ),
            const Icon(Icons.directions_rounded, color: Color(0xFF2196F3), size: 24), // Changed to blue
          ],
        ),
      ),
    );
  }

  Widget _buildDoctorCard() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Select Doctor", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 8),
            _isLoadingDoctors
                ? const LinearProgressIndicator()
                : DropdownButtonFormField<String>(
                    initialValue: _selectedDoctorId,
                    isExpanded: true,
                    hint: const Text("Select Doctor"),
                    // 🎨 Premium curved corners for the dropdown menu list
                    borderRadius: BorderRadius.circular(20),
                    dropdownColor: Colors.white,
                    elevation: 8,
                    decoration: _curvedDropdownDecoration().copyWith(
                      suffixIcon: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey.shade600),
                    ),
                    style: const TextStyle(
                      fontSize: 15,
                      color: Color(0xFF1E293B),
                      fontWeight: FontWeight.w600, // Bold text in dropdown list
                    ),
                    items: _doctors.map((d) => DropdownMenuItem(
                      value: d['id'] as String, 
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8.0), // 💡 Extra polish for spacing
                        child: Text(d['name'], style: const TextStyle(fontWeight: FontWeight.w600)), // Bold doctor name
                      ),
                    )).toList(),
                    onChanged: (val) {
                      setState(() { 
                        _selectedDoctorId = val; 
                        _selectedTimeSlot = null;
                        _consultationFee = 0; // Reset fee
                      });
                      _fetchAvailableSlots();
                      _fetchConsultationFee(); // Fetch new doctor's fee
                    },
                  ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateTimeCard() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Date & Time", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_selectedDate == null ? "Tap to select Date" : DateFormat('EEEE, MMM dd').format(_selectedDate!)),
              trailing: const Icon(Icons.calendar_month, color: Color(0xFF2196F3)), // Changed to blue
              onTap: () async {
                final date = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now(),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 30)));
                if (date != null) {
                  setState(() { _selectedDate = date; _selectedTimeSlot = null; });
                  _fetchAvailableSlots();
                }
              },
            ),
            // Divider removed - cleaner look without the line
            if (_isLoadingSlots)
              const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
            else if (_selectedDate != null && _availableTimeSlots.isEmpty)
              _buildProfessionalNote(message: "No slots available for this date.", icon: Icons.event_busy_rounded, color: Colors.orange.shade800)
            else if (_availableTimeSlots.isNotEmpty)
              DropdownButtonFormField<String>(
                initialValue: _selectedTimeSlot,
                hint: const Text("Choose an available slot"),
                // 🎨 Premium curved corners for the dropdown menu list
                borderRadius: BorderRadius.circular(20),
                dropdownColor: Colors.white,
                elevation: 8,
                decoration: _curvedDropdownDecoration().copyWith(
                  suffixIcon: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey.shade600),
                ),
                style: const TextStyle(
                  fontSize: 15,
                  color: Color(0xFF1E293B),
                  fontWeight: FontWeight.w600, // Bold text in dropdown list
                ),
                items: _availableTimeSlots.map((s) => DropdownMenuItem(
                  value: s, 
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8.0), // 💡 Extra polish for spacing
                    child: Text(s, style: const TextStyle(fontWeight: FontWeight.w600)), // Bold time slot
                  ),
                )).toList(),
                onChanged: (val) => setState(() => _selectedTimeSlot = val),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotesCard() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Notes (Optional)", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 8),
            TextField(controller: _notesController, maxLines: 2, decoration: InputDecoration(hintText: "Reason for visit...", border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
          ],
        ),
      ),
    );
  }

  Widget _buildProfessionalNote({required String message, required IconData icon, required Color color}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withOpacity(0.05), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withOpacity(0.2))),
      child: Row(children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(message, style: TextStyle(fontSize: 13, color: color, fontWeight: FontWeight.w500))),
      ]),
    );
  }

   Widget _buildConsultationFeeCard() {
    if (_selectedDoctorId == null) return const SizedBox.shrink();
    
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: _hasActiveSmartPlan 
          ? const Color(0xFFDCFCE7) // Green if Smart Plan
          : const Color(0xFFDBEAFE), // Blue if regular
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
                    Icon(
                      Icons.currency_rupee_rounded,
                      color: _hasActiveSmartPlan 
                          ? const Color(0xFF166534) 
                          : const Color(0xFF1E40AF),
                      size: 24,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Consultation Fee',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: _hasActiveSmartPlan 
                            ? const Color(0xFF166534) 
                            : const Color(0xFF1E40AF),
                      ),
                    ),
                  ],
                ),
                if (_isLoadingFee)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: _hasActiveSmartPlan 
                          ? const Color(0xFF166534) 
                          : const Color(0xFF2563EB),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _hasActiveSmartPlan ? 'FREE' : '₹$_consultationFee',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (_hasActiveSmartPlan)
              Text(
                'Your SmartCare Plan covers this consultation',
                style: TextStyle(
                  fontSize: 13,
                  color: const Color(0xFF166534),
                  fontWeight: FontWeight.w500,
                ),
              )
            else
              Text(
                'Amount payable via Razorpay',
                style: TextStyle(
                  fontSize: 13,
                  color: const Color(0xFF1E40AF),
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 55,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF2196F3), // Changed to match app blue theme
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 16),
        ),
        onPressed: (_isSubmitting || _selectedTimeSlot == null) ? null : _bookAppointment,
        child: _isSubmitting 
            ? const CircularProgressIndicator(color: Colors.white) 
            : const Text(
                "Confirm Appointment", 
                style: TextStyle(
                  color: Colors.white, 
                  fontWeight: FontWeight.bold, 
                  fontSize: 16,
                ),
              ),
      ),
    );
  }
}

// ================= 🍎 FACE-ID ANIMATION WITH HAPTICS =================

class _FaceIDAnimatedTick extends StatefulWidget {
  const _FaceIDAnimatedTick();

  @override
  State<_FaceIDAnimatedTick> createState() => _FaceIDAnimatedTickState();
}

class _FaceIDAnimatedTickState extends State<_FaceIDAnimatedTick> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _circleAnimation;
  late Animation<double> _checkAnimation;
  bool _hapticTriggered = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));

    _circleAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.6, curve: Curves.easeInOut)),
    );

    _checkAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.5, 1.0, curve: Curves.easeOutBack)),
    );

    _controller.addListener(() {
      // 📳 Trigger haptic feedback at the peak of the tick drawing (around 90% completion)
      if (_controller.value > 0.9 && !_hapticTriggered) {
        HapticFeedback.mediumImpact(); 
        _hapticTriggered = true;
      }
    });

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          size: const Size(100, 100),
          painter: _FaceIDPainter(
            circleProgress: _circleAnimation.value,
            checkProgress: _checkAnimation.value,
          ),
        );
      },
    );
  }
}

class _FaceIDPainter extends CustomPainter {
  final double circleProgress;
  final double checkProgress;

  _FaceIDPainter({required this.circleProgress, required this.checkProgress});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.green
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Draw Circle
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), -1.5708, 6.28319 * circleProgress, false, paint);

    // Draw Tick
    if (checkProgress > 0) {
      final path = Path();
      path.moveTo(size.width * 0.28, size.height * 0.52);
      path.lineTo(size.width * 0.45, size.height * 0.68);
      path.lineTo(size.width * 0.72, size.height * 0.35);

      final metrics = path.computeMetrics().first;
      final extractPath = metrics.extractPath(0, metrics.length * checkProgress);
      canvas.drawPath(extractPath, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}