import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:health_connect/core/notification_service.dart';
import 'time_slot_selector.dart';

class PatientAppointmentPage extends StatefulWidget {
  final String patientId;

  const PatientAppointmentPage({
    super.key,
    required this.patientId,
  });

  @override
  State<PatientAppointmentPage> createState() => _PatientAppointmentPageState();
}

class _PatientAppointmentPageState extends State<PatientAppointmentPage> {
  final _formKey = GlobalKey<FormState>();
  String? _selectedDoctorId;
  final _notesController = TextEditingController();
  
  DateTime? _selectedDate;
  String? _selectedTimeSlot;
  List<String> _availableTimeSlots = [];
  bool _isLoadingSlots = false;
  bool _showForm = false;

  void _showSnackBar({
    required String message,
    Color backgroundColor = const Color(0xFF10B981),
    IconData icon = Icons.check_circle_outline,
    Duration duration = const Duration(seconds: 3),
  }) {
    if (!mounted) return;
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 600;
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: isMobile ? 20 : 24),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        backgroundColor: backgroundColor,
        duration: duration,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: EdgeInsets.all(isMobile ? 8 : 16),
      ),
    );
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: Color(0xFF8B5CF6)),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _selectedTimeSlot = null; // Clear time slot when date changes
      });
      
      // Fetch available slots for the new date
      await _fetchAvailableSlots();
    }
  }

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
        // Clear selected slot if it's no longer available
        if (_selectedTimeSlot != null && !_availableTimeSlots.contains(_selectedTimeSlot)) {
          _selectedTimeSlot = null;
        }
        _isLoadingSlots = false;
      });
    } catch (e) {
      print('Error fetching time slots: $e');
      setState(() {
        _availableTimeSlots = [];
        _isLoadingSlots = false;
      });
    }
  }

  Future<void> _bookAppointment() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDoctorId == null || _selectedDate == null || _selectedTimeSlot == null) {
      _showSnackBar(message: 'Please complete all fields', backgroundColor: Colors.orange.shade700);
      return;
    }

    try {
      final patientDoc = await FirebaseFirestore.instance.collection('patients').doc(widget.patientId).get();
      String patientName = patientDoc.exists ? (patientDoc.data()?['name'] ?? "Guest") : "Guest";

      final doctorDoc = await FirebaseFirestore.instance.collection('doctors').doc(_selectedDoctorId).get();
      final doctorData = doctorDoc.data() as Map<String, dynamic>;

      final appointmentData = {
        'patientId': widget.patientId,
        'patientName': patientName,
        'doctorId': _selectedDoctorId,
        'doctorName': doctorData['name'],
        'specialization': doctorData['specialization'],
        'hospitalName': doctorData['hospitalName'],
        'hospitalId': doctorData['hospitalId'],
        'date': Timestamp.fromDate(_selectedDate!),
        'time': _selectedTimeSlot, // Use selected time slot string
        'notes': _notesController.text.trim(),
        'status': 'Scheduled',
        'createdAt': FieldValue.serverTimestamp(),
      };

      final docRef = await FirebaseFirestore.instance.collection('appointments').add(appointmentData);

      // Notification Logic
      try {
        final timeFormat = DateFormat('h:mm a');
        final timeOnly = timeFormat.parse(_selectedTimeSlot!);
        final appointmentDateTime = DateTime(_selectedDate!.year, _selectedDate!.month, _selectedDate!.day, timeOnly.hour, timeOnly.minute);
        final reminderTime = appointmentDateTime.subtract(const Duration(hours: 1));

        if (reminderTime.isAfter(DateTime.now())) {
          await NotificationService().scheduleAppointmentReminder(
            appointmentId: docRef.id,
            title: 'Appointment Reminder',
            body: 'Appointment with ${doctorData['name']} in 1 hour',
            scheduledTime: reminderTime,
          );
        }
      } catch (e) { print('Notification Error: $e'); }

      _showSnackBar(message: 'Appointment booked successfully!', backgroundColor: const Color(0xFF10B981));
      
      setState(() {
        _selectedDoctorId = null;
        _selectedDate = null;
        _selectedTimeSlot = null;
        _availableTimeSlots = [];
        _showForm = false;
        _notesController.clear();
      });
    } catch (e) {
      _showSnackBar(message: 'Error: $e', backgroundColor: Colors.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTopHeader(),
                  const SizedBox(height: 24),
                  if (_showForm) _buildBookingForm() else _buildAddPrompt(),
                  const SizedBox(height: 32),
                  const Text("Upcoming Visits", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
          _buildAppointmentsListSliver(),
        ],
      ),
    );
  }

  Widget _buildTopHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text("Appointments", style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
            Text("Track and schedule medical visits", style: TextStyle(fontSize: 14, color: Color(0xFF64748B))),
          ],
        ),
        CircleAvatar(
          backgroundColor: const Color(0xFF8B5CF6).withOpacity(0.1),
          child: const Icon(Icons.history_rounded, color: Color(0xFF8B5CF6)),
        )
      ],
    );
  }

  Widget _buildAddPrompt() {
    return InkWell(
      onTap: () => setState(() => _showForm = true),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF8B5CF6), Color(0xFF6366F1)]),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: const Color(0xFF8B5CF6).withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 8))],
        ),
        child: Row(
          children: [
            const Icon(Icons.add_circle_outline, color: Colors.white, size: 30),
            const SizedBox(width: 16),
            const Text("Book New Appointment", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            const Spacer(),
            const Icon(Icons.arrow_forward_ios, color: Colors.white54, size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildBookingForm() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("New Appointment", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                IconButton(onPressed: () => setState(() => _showForm = false), icon: const Icon(Icons.close, size: 20)),
              ],
            ),
            const Divider(),
            const SizedBox(height: 16),
            _buildDoctorDropdown(),
            const SizedBox(height: 24),
            // Date Picker
            Row(
              children: [
                Expanded(child: _buildPickerTile(
                  label: _selectedDate == null ? "Date" : DateFormat('MMM dd, yyyy').format(_selectedDate!),
                  icon: Icons.calendar_month,
                  onTap: () => _selectDate(context),
                  isActive: _selectedDate != null,
                )),
              ],
            ),
            const SizedBox(height: 24),
            // Time Slot Selector Header
            Row(
              children: [
                Icon(Icons.schedule, size: 20, color: Colors.teal.shade700),
                const SizedBox(width: 8),
                const Text(
                  "Available Time Slots *",
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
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
            const SizedBox(height: 16),
            TextFormField(
              controller: _notesController,
              decoration: _inputDecoration(label: "Consultation Reason", icon: Icons.edit_note),
              maxLines: 2,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: _bookAppointment,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                child: const Text("Confirm Schedule", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDoctorDropdown() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('doctors').snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const LinearProgressIndicator();
        return DropdownButtonFormField<String>(
          decoration: _inputDecoration(label: "Select Specialist", icon: Icons.medical_services_rounded),
          items: snapshot.data!.docs.map((doc) {
            final d = doc.data() as Map<String, dynamic>;
            return DropdownMenuItem(value: doc.id, child: Text("${d['name']} (${d['specialization']})", style: const TextStyle(fontSize: 14)));
          }).toList(),
          onChanged: (v) async {
            setState(() => _selectedDoctorId = v);
            // Fetch slots when doctor is selected
            await _fetchAvailableSlots();
          },
        );
      },
    );
  }

  Widget _buildPickerTile({required String label, required IconData icon, required VoidCallback onTap, required bool isActive}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFF8B5CF6).withOpacity(0.05) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isActive ? const Color(0xFF8B5CF6) : Colors.transparent),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: isActive ? const Color(0xFF8B5CF6) : Colors.grey),
            const SizedBox(width: 8),
            Flexible(child: Text(label, style: TextStyle(fontSize: 13, fontWeight: isActive ? FontWeight.bold : FontWeight.normal, color: isActive ? const Color(0xFF8B5CF6) : Colors.grey.shade700), overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    );
  }

  Widget _buildAppointmentsListSliver() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('appointments').where('patientId', isEqualTo: widget.patientId).orderBy('date', descending: true).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SliverToBoxAdapter(child: Center(child: CircularProgressIndicator()));
        final docs = snapshot.data!.docs;
        if (docs.isEmpty) return const SliverToBoxAdapter(child: Center(child: Text("No appointments scheduled")));

        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final data = docs[index].data() as Map<String, dynamic>;
                return _buildAppointmentCard(data, docs[index].id);
              },
              childCount: docs.length,
            ),
          ),
        );
      },
    );
  }

  Widget _buildAppointmentCard(Map<String, dynamic> data, String id) {
    final status = data['status'] ?? 'scheduled';
    final date = (data['date'] as Timestamp).toDate();
    final color = _getStatusColor(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                height: 48, width: 48,
                decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(Icons.person_pin, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(data['doctorName'] ?? "Doctor", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    Text(data['specialization'] ?? "Specialist", style: const TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                child: Text(status, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(height: 1)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(children: [
                const Icon(Icons.calendar_month, size: 14, color: Colors.grey),
                const SizedBox(width: 4),
                Text(DateFormat('MMM dd, yyyy').format(date), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                const SizedBox(width: 12),
                const Icon(Icons.access_time, size: 14, color: Colors.grey),
                const SizedBox(width: 4),
                Text(data['time'] ?? "--:--", style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
              ]),
              if (status == 'scheduled')
                TextButton(
                  onPressed: () => _cancelAppointment(id),
                  child: const Text("Cancel", style: TextStyle(color: Colors.red, fontSize: 13, fontWeight: FontWeight.bold)),
                )
            ],
          )
        ],
      ),
    );
  }

  Color _getStatusColor(String s) {
    if (s == 'scheduled') return Colors.blue;
    if (s == 'completed') return Colors.green;
    return Colors.red;
  }

  InputDecoration _inputDecoration({required String label, required IconData icon}) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: const Color(0xFF8B5CF6), size: 20),
      labelStyle: const TextStyle(fontSize: 14, color: Colors.grey),
      filled: true,
      fillColor: const Color(0xFFF1F5F9),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      contentPadding: const EdgeInsets.symmetric(vertical: 16),
    );
  }

  Future<void> _cancelAppointment(String id) async {
    // Reusing your cancellation logic...
    bool? confirm = await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text("Cancel?"),
        content: const Text("Confirm cancellation of this appointment."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text("No")),
          ElevatedButton(onPressed: () => Navigator.pop(c, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.red), child: const Text("Yes, Cancel")),
        ],
      )
    );
    if (confirm == true) {
       await FirebaseFirestore.instance.collection('appointments').doc(id).update({'status': 'cancelled'});
       await NotificationService().cancelNotification(id);
       _showSnackBar(message: "Appointment Cancelled", backgroundColor: Colors.orange);
    }
  }
}