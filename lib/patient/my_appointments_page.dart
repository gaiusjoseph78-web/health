import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import 'custom_snackbar_util.dart';

class MyAppointmentsPage extends StatefulWidget {
  final String patientId;

  const MyAppointmentsPage({super.key, required this.patientId});

  @override
  State<MyAppointmentsPage> createState() => _MyAppointmentsPageState();
}

class _MyAppointmentsPageState extends State<MyAppointmentsPage> {
  // Theme constants
  static const Color accentBlue = Color(0xFF2196F3);
  static const Color slate800 = Color(0xFF1E293B);
  static const Color slate500 = Color(0xFF64748B);
  static const Color bgColor = Color(0xFFF8FAFC);

  bool isLoading = true;
  List<Map<String, dynamic>> upcomingAppointments = [];
  bool hasActiveSmartPlan = false;
  bool isCheckingPlan = true;
  
  // OPTIMIZATION: Cache timestamps
  DateTime? _lastAppointmentsLoad;
  static const Duration _appointmentsCacheDuration = Duration(minutes: 2);

  @override
  void initState() {
    super.initState();
    _checkSmartCarePlan();
    _loadUpcomingAppointments();
  }

  // OPTIMIZATION: Cache for SmartCare plan status
  DateTime? _lastPlanCheck;
  static const Duration _planCacheDuration = Duration(minutes: 5);

  Future<void> _checkSmartCarePlan() async {
    // Check cache first
    final now = DateTime.now();
    if (_lastPlanCheck != null && 
        now.difference(_lastPlanCheck!) < _planCacheDuration) {
      print('Using cached SmartCare plan status');
      setState(() => isCheckingPlan = false);
      return;
    }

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
        _lastPlanCheck = now; // Update cache timestamp
      });

      print('SmartCare Plan Status for Reschedule: ${hasActiveSmartPlan ? "ACTIVE" : "NOT ACTIVE"}');
    } catch (e) {
      print('Error checking SmartCare plan: $e');
      setState(() {
        hasActiveSmartPlan = false;
        isCheckingPlan = false;
      });
    }
  }

  Future<void> _loadUpcomingAppointments() async {
    // OPTIMIZATION: Check cache first
    final now = DateTime.now();
    if (_lastAppointmentsLoad != null && 
        now.difference(_lastAppointmentsLoad!) < _appointmentsCacheDuration &&
        upcomingAppointments.isNotEmpty) {
      print('Using cached appointments data');
      return; // Use cached data
    }

    setState(() => isLoading = true);

    try {
      print('Loading appointments for patient: ${widget.patientId}');
      print('Current time: $now');
      
      // OPTIMIZATION: Add ordering and limit to query
      final snapshot = await FirebaseFirestore.instance
          .collection('appointments')
          .where('patientId', isEqualTo: widget.patientId)
          .orderBy('appointmentDate', descending: false) // Order by date ascending
          .limit(50) // Limit to most recent 50 appointments
          .get();

      print('Total documents fetched: ${snapshot.docs.length}');
      
      List<Map<String, dynamic>> appointments = [];

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final statusRaw = data['status'];
        final status = statusRaw?.toString().toLowerCase() ?? '';
        final docId = doc.id;
        
        print('\nChecking appointment $docId:');
        print('  - Status (raw): $statusRaw');
        print('  - Status (processed): "$status"');
        print('  - Patient ID: ${data['patientId']}');
        
        // Only show scheduled appointments (case-insensitive)
        if (status != 'scheduled') {
          print('  - ❌ Skipping: Status is "$status" (not "scheduled")');
          continue;
        }

        Timestamp? dateTimestamp;
        String dateSource = '';
        
        if (data.containsKey('appointmentDate') && data['appointmentDate'] != null) {
          dateTimestamp = data['appointmentDate'] as Timestamp;
          dateSource = 'appointmentDate';
          print('  - Found appointmentDate: ${dateTimestamp.toDate()}');
        } else if (data.containsKey('date') && data['date'] != null) {
          dateTimestamp = data['date'] as Timestamp;
          dateSource = 'date field';
          print('  - Found date field: ${dateTimestamp.toDate()}');
        } else {
          print('  - ❌ Skipping: No date field found (checked appointmentDate, date)');
          print('  - Available fields: ${data.keys.join(", ")}');
          continue;
        }

        final appointmentDate = dateTimestamp.toDate();
        
        // Only show future appointments (also include today's appointments)
        final startOfDay = DateTime(now.year, now.month, now.day);
        final appointmentDay = DateTime(appointmentDate.year, appointmentDate.month, appointmentDate.day);
        
        if (appointmentDay.isBefore(startOfDay)) {
          print('  - ❌ Skipping: Date is in the past ($appointmentDate)');
          continue;
        }

        print('  - ✅ VALID: Status=$status, Date=$dateSource ($appointmentDate)');
        appointments.add({
          ...data,
          'id': doc.id,
          'appointmentDate': appointmentDate,
        });
      }

      print('\n=================================');
      print('Total valid appointments: ${appointments.length}');
      print('=================================\n');

      // Sort by date (soonest first)
      if (appointments.isNotEmpty) {
        appointments.sort((a, b) {
          final dateA = a['appointmentDate'] as DateTime;
          final dateB = b['appointmentDate'] as DateTime;
          return dateA.compareTo(dateB);
        });
      }

      setState(() {
        upcomingAppointments = appointments;
        isLoading = false;
        _lastAppointmentsLoad = now; // Update cache timestamp
      });
      
      print('State updated: Showing ${upcomingAppointments.length} appointments');
      print('Cache updated at: $now');
      
      if (appointments.isEmpty) {
        print('\n⚠️ WARNING: No appointments found!');
        print('Possible reasons:');
        print('1. No appointments exist for this patient');
        print('2. All appointments have status other than "scheduled"');
        print('3. All appointments are in the past');
        print('4. Missing appointmentDate field');
      }
    } catch (e) {
      print('❌ ERROR loading upcoming appointments: $e');
      print('Stack trace: ${StackTrace.current}');
      setState(() => isLoading = false);
      if (mounted) {
        CustomSnackBarUtil.error(
          context: context,
          message: 'Error loading appointments: ${e.toString()}',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text(
          'My Appointments',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF2196F3), Color(0xFF64B5F6)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: RefreshIndicator(
        onRefresh: _loadUpcomingAppointments,
        child: isLoading
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: accentBlue),
                    SizedBox(height: 16),
                    Text(
                      'Loading your appointments...',
                      style: TextStyle(
                        fontSize: 14,
                        color: slate500,
                      ),
                    ),
                  ],
                ),
              )
            : upcomingAppointments.isEmpty
                ? _buildEmptyState()
                : _buildAppointmentsList(),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: accentBlue.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.event_available,
                size: 80,
                color: accentBlue.withOpacity(0.5),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'No Upcoming Appointments',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: slate800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'You don\'t have any scheduled appointments at the moment.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(context);
              },
              icon: const Icon(Icons.add_circle_outline),
              label: const Text('Book New Appointment'),
              style: ElevatedButton.styleFrom(
                backgroundColor: accentBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppointmentsList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: upcomingAppointments.length,
      itemBuilder: (context, index) {
        final appointment = upcomingAppointments[index];
        return _AppointmentCard(
          appointment: appointment,
          onRefresh: _loadUpcomingAppointments,
          hasActiveSmartPlan: hasActiveSmartPlan,
        );
      },
    );
  }
}

// ================= APPOINTMENT CARD =================

class _AppointmentCard extends StatefulWidget {
  final Map<String, dynamic> appointment;
  final VoidCallback onRefresh;
  final bool hasActiveSmartPlan;

  const _AppointmentCard({
    required this.appointment,
    required this.onRefresh,
    required this.hasActiveSmartPlan,
  });

  @override
  State<_AppointmentCard> createState() => _AppointmentCardState();
}

class _AppointmentCardState extends State<_AppointmentCard> {
  bool isExpanded = false;

  // Theme constants
  static const Color accentBlue = Color(0xFF2196F3);
  static const Color slate800 = Color(0xFF1E293B);
  static const Color slate500 = Color(0xFF64748B);

  void _showSnackBar({
    required String message,
    Color backgroundColor = Colors.green,
    IconData icon = Icons.check_circle_outline,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(message, style: const TextStyle(fontWeight: FontWeight.w500)),
            ),
          ],
        ),
        backgroundColor: backgroundColor,
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  Widget _buildPaymentInfo() {
    final isPaid = widget.appointment['isPaid'] ?? false;
    final paymentMethod = widget.appointment['paymentMethod']?.toString() ?? '';
    final consultationFee = widget.appointment['consultationFee'];
    final amountPaid = widget.appointment['amountPaid'];
    final paymentId = widget.appointment['paymentId'];

    // Determine fee to display
    int feeToShow = 0;
    if (amountPaid != null && amountPaid.toString().isNotEmpty) {
      feeToShow = int.tryParse(amountPaid.toString()) ?? 0;
    } else if (consultationFee != null) {
      feeToShow = int.tryParse(consultationFee.toString()) ?? 0;
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isPaid ? const Color(0xFFDCFCE7) : const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isPaid ? const Color(0xFF166534) : const Color(0xFFEA580C),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    isPaid ? Icons.payment_rounded : Icons.pending_actions_rounded,
                    color: isPaid ? const Color(0xFF166534) : const Color(0xFFEA580C),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Payment Details',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isPaid ? const Color(0xFF166534) : const Color(0xFFEA580C),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isPaid ? const Color(0xFF166534) : const Color(0xFFEA580C),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isPaid ? 'PAID' : 'PENDING',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          
          // Fee Amount
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Consultation Fee:',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade700,
                ),
              ),
              Text(
                '₹${feeToShow.toString()}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: slate800,
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 6),
          
          // Amount Paid
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Amount Paid:',
                style: TextStyle(
                  fontSize: 13,
                  color: isPaid ? const Color(0xFF166534) : const Color(0xFFEA580C),
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '₹${feeToShow.toString()}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: isPaid ? const Color(0xFF166534) : const Color(0xFFEA580C),
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 6),
          
          // Payment Method
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Payment Method:',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade700,
                ),
              ),
              Text(
                paymentMethod.isEmpty ? 'Not specified' : paymentMethod,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey.shade800,
                ),
              ),
            ],
          ),
          
          // Payment ID (if available)
          if (paymentId != null && paymentId.toString().isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Transaction ID:',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
                Flexible(
                  child: Text(
                    paymentId,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade600,
                      fontFamily: 'monospace',
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appointmentDate = widget.appointment['appointmentDate'] as DateTime;
    final timeString = widget.appointment['appointmentTime'] ?? 'Time not set';
    final doctorName = widget.appointment['doctorName'] ?? 'Doctor';
    final hospitalName = widget.appointment['hospitalName'] ?? 'Hospital';
    final specialization = widget.appointment['specialization'] ?? 'Consultation';

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              accentBlue.withOpacity(0.05),
              Colors.white,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            // Header Section
            InkWell(
              onTap: () {
                setState(() {
                  isExpanded = !isExpanded;
                });
              },
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    // Icon with background
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: accentBlue.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.calendar_today_rounded,
                        color: accentBlue,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 16),
                    // Details
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Dr. $doctorName',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: slate800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            hospitalName,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(Icons.calendar_today, size: 14, color: Colors.grey.shade500),
                              const SizedBox(width: 4),
                              Text(
                                DateFormat('MMM dd, yyyy').format(appointmentDate),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade700,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Icon(Icons.access_time, size: 14, color: Colors.grey.shade500),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  timeString,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade700,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // Expand/Collapse indicator
                    Icon(
                      isExpanded ? Icons.expand_less : Icons.expand_more,
                      color: Colors.grey.shade400,
                      size: 28,
                    ),
                  ],
                ),
              ),
            ),

            // Expanded Details Section
            if (isExpanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Divider(height: 1),
                    const SizedBox(height: 12),

                    // Specialization
                    if (specialization.isNotEmpty && specialization != 'null')
                      _InfoRow(
                        icon: Icons.local_hospital_rounded,
                        label: 'Specialization',
                        value: specialization,
                        color: Colors.orange,
                      ),

                    const SizedBox(height: 12),

                    // Notes
                    if (widget.appointment['notes'] != null &&
                        widget.appointment['notes'].toString().isNotEmpty)
                      _InfoRow(
                        icon: Icons.note_alt_rounded,
                        label: 'Notes',
                        value: widget.appointment['notes'],
                        color: Colors.blue,
                      ),

                    const SizedBox(height: 12),

                    // Payment Information
                    _buildPaymentInfo(),

                    const SizedBox(height: 20),

                    // Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: _ActionButton(
                            icon: Icons.schedule,
                            label: 'Reschedule',
                            color: accentBlue,
                            onPressed: () => _showRescheduleDialog(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _ActionButton(
                            icon: Icons.cancel_rounded,
                            label: 'Cancel',
                            color: Colors.red,
                            onPressed: () => _showCancelDialog(),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _InfoRow({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    color: slate800,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showCancelDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 48),
        title: const Text(
          'Cancel Appointment?',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Are you sure you want to cancel this appointment? This action cannot be undone.',
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Keep Appointment'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _cancelAppointment();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Cancel Appointment'),
          ),
        ],
      ),
    );
  }

  Future<void> _cancelAppointment() async {
    try {
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(widget.appointment['id'])
          .update({
            'status': 'cancelled',
            'cancelledAt': FieldValue.serverTimestamp(),
          });

      if (mounted) {
        _showSnackBar(
          message: 'Appointment cancelled successfully',
          backgroundColor: Colors.green,
          icon: Icons.check_circle_outline,
        );
        widget.onRefresh();
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar(
          message: 'Error: ${e.toString()}',
          backgroundColor: Colors.red,
          icon: Icons.error_outline,
        );
      }
    }
  }

  void _showRescheduleDialog() {
    final DateTime currentDate = widget.appointment['appointmentDate'];
    final String currentTime = widget.appointment['appointmentTime'] ?? '';
    final String? doctorId = widget.appointment['doctorId'];

    DateTime selectedDate = currentDate;
    String? selectedTime;
    List<String> availableSlots = [];
    bool isLoadingSlots = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          title: const Row(
            children: [
              Icon(Icons.schedule, color: accentBlue),
              SizedBox(width: 12),
              Text(
                'Reschedule',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Current appointment info
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.amber.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, color: Colors.amber, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Current Appointment',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.amber,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${DateFormat('EEE, MMM dd, yyyy').format(currentDate)} at $currentTime',
                              style: const TextStyle(fontSize: 12, color: slate800),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Date picker
                Text(
                  'Select New Date',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: slate800,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today, color: accentBlue),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          DateFormat('EEEE, MMMM dd, yyyy').format(selectedDate),
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_calendar, color: accentBlue),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: selectedDate,
                            firstDate: DateTime.now().add(const Duration(days: 1)),
                            lastDate: DateTime.now().add(const Duration(days: 365)),
                          );
                          if (picked != null) {
                            setDialogState(() {
                              selectedDate = picked;
                              selectedTime = null; // Reset time selection
                              availableSlots = [];
                            });
                            // Fetch available slots for new date
                            setDialogState(() => isLoadingSlots = true);
                            if (doctorId != null) {
                              final slots = await _fetchAvailableTimeSlots(doctorId, picked);
                              setDialogState(() {
                                availableSlots = slots;
                                isLoadingSlots = false;
                              });
                            }
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // SmartCare Plan Badge
                if (widget.hasActiveSmartPlan)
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
                                'You can select any time slot - all are FREE with your plan!',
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

                const SizedBox(height: 16),

                // Time selection - Different UI based on SmartCare Plan status
                if (widget.hasActiveSmartPlan) ...[
                  // FREE MODE: Show all configured time slots (ignore bookings)
                  Text(
                    'Select Any Time Slot',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: slate800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (isLoadingSlots)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    )
                  else
                    _buildAllTimeSlotsSelector(
                      doctorId: doctorId,
                      selectedDate: selectedDate,
                      selectedTime: selectedTime,
                      onTimeSelected: (time) {
                        setDialogState(() {
                          selectedTime = time;
                        });
                      },
                    ),
                ] else ...[
                  // RESTRICTED MODE: Show only available slots
                  Text(
                    'Select Available Time Slot',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: slate800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (isLoadingSlots)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    )
                  else if (availableSlots.isEmpty)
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
                              'No time slots available for this date. Please select another date.',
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
                        final isSelected = selectedTime == slot;
                        return GestureDetector(
                          onTap: () {
                            setDialogState(() {
                              selectedTime = slot;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            decoration: BoxDecoration(
                              color: isSelected ? accentBlue : Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected ? accentBlue : Colors.grey.shade300,
                              ),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: accentBlue.withOpacity(0.3),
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
                                color: isSelected ? Colors.white : slate800,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                ],
                const SizedBox(height: 20),

                // Reason field
                Text(
                  'Reason for rescheduling (optional)',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: slate800,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Brief reason (e.g., scheduling conflict)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    contentPadding: const EdgeInsets.all(12),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: selectedTime != null && availableSlots.isNotEmpty
                  ? () {
                      Navigator.pop(context);
                      _rescheduleAppointment(selectedDate, selectedTime!);
                    }
                  : null,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Confirm Reschedule'),
              style: ElevatedButton.styleFrom(
                backgroundColor: accentBlue,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.grey.shade300,
                disabledForegroundColor: Colors.grey.shade500,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Fetch available time slots for a doctor on a specific date
  Future<List<String>> _fetchAvailableTimeSlots(String doctorId, DateTime date) async {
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
      final availableSlots = configuredSlots
          .where((slot) => !bookedTimes.contains(slot))
          .toList();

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

  Future<void> _rescheduleAppointment(DateTime newDate, String newTime) async {
    try {
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(widget.appointment['id'])
          .update({
            'appointmentDate': Timestamp.fromDate(newDate),
            'appointmentTime': newTime,
            'status': 'Scheduled',
            'rescheduledAt': FieldValue.serverTimestamp(),
          });

      if (mounted) {
        _showSnackBar(
          message: 'Appointment rescheduled successfully!',
          backgroundColor: Colors.green,
          icon: Icons.check_circle_outline,
        );
        widget.onRefresh();
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar(
          message: 'Error rescheduling: ${e.toString()}',
          backgroundColor: Colors.red,
          icon: Icons.error_outline,
        );
      }
    }
  }
}

// ================= ACTION BUTTON WIDGET =================

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onPressed;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }
}

/// Build time slots selector showing ALL configured slots (for SmartCare Plan users)
Widget _buildAllTimeSlotsSelector({
  required String? doctorId,
  required DateTime selectedDate,
  required String? selectedTime,
  required Function(String) onTimeSelected,
}) {
  if (doctorId == null) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: const Text(
        'Doctor information not available',
        style: TextStyle(fontSize: 12, color: Colors.orange),
      ),
    );
  }

  return FutureBuilder<List<String>>(
    future: _fetchConfiguredTimeSlots(doctorId, selectedDate),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Padding(
          padding: EdgeInsets.all(20),
          child: Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        );
      }

      if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
        return Container(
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
                  'No time slots configured for this date. Please select another date or contact support.',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: Colors.orange.shade800,
                  ),
                ),
              ),
            ],
          ),
        );
      }

      final allSlots = snapshot.data!;

      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: allSlots.map((slot) {
          final isSelected = selectedTime == slot;
          return GestureDetector(
            onTap: () => onTimeSelected(slot),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFF7C3AED) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? const Color(0xFF7C3AED) : Colors.grey.shade300,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: const Color(0xFF7C3AED).withOpacity(0.3),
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
      );
    },
  );
}

/// Fetch all configured time slots for a doctor on a specific date (ignoring bookings)
Future<List<String>> _fetchConfiguredTimeSlots(String doctorId, DateTime date) async {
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
    final String dayName = [
      'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
    ][date.weekday - 1];
    
    final daySchedule = schedule[dayName] as Map<String, dynamic>?;

    if (daySchedule == null || !(daySchedule['enabled'] ?? false)) {
      return []; // Doctor not available on this day
    }

    // Get configured time slots for this day (ALL slots, ignoring bookings)
    final configuredSlots = List<String>.from(daySchedule['timeSlots'] ?? []);

    return configuredSlots;
  } catch (e) {
    print('Error fetching configured time slots: $e');
    return [];
  }
}
