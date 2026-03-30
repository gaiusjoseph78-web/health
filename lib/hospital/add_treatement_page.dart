import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';

class AddTreatmentPage extends StatefulWidget {
  final String patientId;
  final String hospitalId;
  final String? appointmentId;

  const AddTreatmentPage({
    super.key,
    required this.patientId,
    required this.hospitalId,
    this.appointmentId,
  });

  @override
  State<AddTreatmentPage> createState() => _AddTreatmentPageState();
}

class _AddTreatmentPageState extends State<AddTreatmentPage> {
  final diagnosisController = TextEditingController();
  final treatmentController = TextEditingController();
  final medicationsController = TextEditingController();
  final notesController = TextEditingController();

  // State variables
  String hospitalName = "Loading...";
  List<Map<String, dynamic>> _doctors = [];
  String? _selectedDoctorId;
  String? _selectedDoctorName; // To store the name specifically for saving

  String selectedType = "General";
  PlatformFile? reportImage;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchHospitalDetails();
    _fetchDoctors(); // Load doctors for this hospital
  }

  Future<void> _fetchHospitalDetails() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('accounts')
          .doc(widget.hospitalId)
          .get();
      if (doc.exists && mounted) {
        setState(() {
          hospitalName = doc.data()?['hospitalName'] ?? doc.data()?['name'] ?? "Hospital";
        });
      }
    } catch (e) {
      debugPrint("Error fetching hospital: $e");
    }
  }

  // --- YOUR DOCTOR FETCH LOGIC ---
  Future<void> _fetchDoctors() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('doctors')
          .where('hospitalId', isEqualTo: widget.hospitalId)
          .get();

      if (mounted) {
        setState(() {
          _doctors = snapshot.docs.map((doc) {
            final data = doc.data();
            return {
              'id': doc.id,
              'name': data['name'] ?? 'Unknown Doctor',
              'specialization': data['specialization'] ?? 'General',
            };
          }).toList();
        });
      }
    } catch (e) {
      print('Error fetching doctors: $e');
    }
  }

  Future<void> pickImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (result != null) {
      setState(() => reportImage = result.files.first);
    }
  }

  Future<void> submit() async {
    if (_isLoading) return;

    if (diagnosisController.text.isEmpty ||
        treatmentController.text.isEmpty ||
        _selectedDoctorId == null) {
      _showSnackBar('Please fill all fields and select a doctor', Colors.orange);
      return;
    }

    setState(() => _isLoading = true);

    try {
      Map<String, dynamic> treatmentData = {
        "patientId": widget.patientId,
        "hospitalId": widget.hospitalId,
        "hospitalName": hospitalName,
        "doctorId": _selectedDoctorId,
        "doctorName": _selectedDoctorName, // Saved for printing/history
        "type": selectedType,
        "diagnosis": diagnosisController.text.trim(),
        "treatmentPlan": treatmentController.text.trim(),
        "medications": medicationsController.text.trim(),
        "notes": notesController.text.trim(),
        "reportImageBase64": reportImage != null ? base64Encode(reportImage!.bytes!) : null,
        "createdAt": Timestamp.now(),
      };

      if (widget.appointmentId != null) {
        treatmentData["appointmentId"] = widget.appointmentId;
      }

      await FirebaseFirestore.instance.collection('treatments').add(treatmentData);

      if (!mounted) return;
      _showSnackBar('Treatment added successfully!', Colors.green);
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) _showSnackBar('Error: $e', Colors.red);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  @override
  void dispose() {
    diagnosisController.dispose();
    treatmentController.dispose();
    medicationsController.dispose();
    notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text("Add Treatment"),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHospitalHeader(),
            const SizedBox(height: 20),

            // --- DOCTOR SELECTION DROPDOWN ---
            _buildSectionLabel("Select Attending Doctor *"),
            _buildDoctorDropdown(),

            const SizedBox(height: 16),
            _buildSectionLabel("Treatment Type"),
            _buildTypeDropdown(),

            const SizedBox(height: 16),
            _buildTextField("Diagnosis *", diagnosisController, 4),

            const SizedBox(height: 16),
            _buildTextField("Treatment Plan *", treatmentController, 4),

            const SizedBox(height: 16),
            _buildTextField("Medications", medicationsController, 3),

            const SizedBox(height: 16),
            _buildTextField("Additional Notes", notesController, 3),

            const SizedBox(height: 20),
            _buildImagePicker(),

            const SizedBox(height: 24),
            _buildSubmitButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildHospitalHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)]),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.blue.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 5))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.local_hospital, color: Colors.white, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(hospitalName,
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text("Patient ID: ${widget.patientId}", style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildDoctorDropdown() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.grey.shade300)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: _selectedDoctorId,
            hint: const Text("Choose a Doctor"),
            isExpanded: true,
            items: _doctors.map((doc) {
              return DropdownMenuItem<String>(
                value: doc['id'],
                child: Text("${doc['name']} (${doc['specialization']})"),
              );
            }).toList(),
            onChanged: (val) {
              setState(() {
                _selectedDoctorId = val;
                _selectedDoctorName = _doctors.firstWhere((d) => d['id'] == val)['name'];
              });
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
    );
  }

  Widget _buildTypeDropdown() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.grey.shade300)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: selectedType,
            isExpanded: true,
            items: [
              'General',
              'Emergency',
              'Surgery',
              'Consultation',
              'Follow-up',
              'Therapy',
              'Medication',
            ].map((type) => DropdownMenuItem(
              value: type,
              child: Text(type),
            )).toList(),
            onChanged: (value) {
              setState(() => selectedType = value!);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(String label, TextEditingController controller, int lines) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionLabel(label),
        TextField(
          controller: controller,
          maxLines: lines,
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
          ),
        ),
      ],
    );
  }

  Widget _buildImagePicker() {
    return Card(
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
                Icon(Icons.image_rounded, size: 20, color: Colors.teal.shade700),
                const SizedBox(width: 8),
                const Text(
                  "Upload Report Image",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: pickImage,
              icon: const Icon(Icons.upload_file_rounded),
              label: const Text("Select Image"),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            if (reportImage != null) ...[
              const SizedBox(height: 12),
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
                      child: Text(
                        reportImage!.name,
                        style: const TextStyle(fontSize: 13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: _isLoading ? null : submit,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF059669),
          foregroundColor: Colors.white,
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: _isLoading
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
                  const Icon(Icons.save_rounded),
                  const SizedBox(width: 8),
                  const Text(
                    "Save Treatment",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}