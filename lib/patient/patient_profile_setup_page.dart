import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'patient_dashboard.dart';
import 'patient_link_page.dart';
import 'custom_snackbar_util.dart';

class PatientProfileSetupPage extends StatefulWidget {
  const PatientProfileSetupPage({super.key});

  @override
  State<PatientProfileSetupPage> createState() => _PatientProfileSetupPageState();
}

class _PatientProfileSetupPageState extends State<PatientProfileSetupPage> {
  final _formKey = GlobalKey<FormState>();
  
  // Controllers for form fields
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _dobController = TextEditingController();
  final _genderController = TextEditingController();
  final _bloodGroupController = TextEditingController();
  final _addressController = TextEditingController();
  final _emergencyContactController = TextEditingController();
  final _emergencyRelationController = TextEditingController();

  bool _isLoading = false;
  String? _selectedGender;
  String? _selectedBloodGroup;

  final List<String> _genders = ['Male', 'Female', 'Other', 'Prefer not to say'];
  final List<String> _bloodGroups = [
    'A+', 'A-', 'B+', 'B-', 'O+', 'O-', 'AB+', 'AB-', 'Unknown'
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _dobController.dispose();
    _genderController.dispose();
    _bloodGroupController.dispose();
    _addressController.dispose();
    _emergencyContactController.dispose();
    _emergencyRelationController.dispose();
    super.dispose();
  }

  /// Calculate age from date of birth (DD/MM/YYYY format)
  int _calculateAgeFromDob(String dob) {
    if (dob.isEmpty) return 0;
    
    try {
      // Parse DD/MM/YYYY format
      final parts = dob.split('/');
      if (parts.length != 3) return 0;
      
      final day = int.parse(parts[0]);
      final month = int.parse(parts[1]);
      final year = int.parse(parts[2]);
      
      final birthDate = DateTime(year, month, day);
      final today = DateTime.now();
      
      int age = today.year - birthDate.year;
      
      // Adjust if birthday hasn't occurred this year yet
      if (today.month < birthDate.month || 
          (today.month == birthDate.month && today.day < birthDate.day)) {
        age--;
      }
      
      return age;
    } catch (e) {
      print('Error calculating age from DOB: $e');
      return 0;
    }
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime(2000),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: const Color(0xFF2196F3),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      _dobController.text = "${picked.day}/${picked.month}/${picked.year}";
    }
  }

  Future<void> _submitProfile() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);

      try {
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) throw "User not authenticated";

        // Generate unique 6-digit patient ID
        final patientIdNumber = await _generatePatientId();
        
        // Calculate age from date of birth
        final age = _calculateAgeFromDob(_dobController.text.trim());

        // Create patient profile in 'patients' collection (without hospital assignment initially)
        final patientRef = FirebaseFirestore.instance.collection('patients').doc();
        
        await patientRef.set({
          'name': _nameController.text.trim(),
          'phone': _phoneController.text.trim(),
          'dateOfBirth': _dobController.text.trim(),
          'age': age.toString(),  // Calculate and store age
          'gender': _selectedGender ?? 'Not specified',
          'bloodGroup': _selectedBloodGroup ?? 'Unknown',
          'address': _addressController.text.trim(),
          'emergencyContact': _emergencyContactController.text.trim(),
          'emergencyRelation': _emergencyRelationController.text.trim(),
          'patientId': patientIdNumber,  // 6-digit unique ID
          'hospitalId': null,  // No hospital assigned initially
          'hospitalName': 'Not Assigned',
          'createdAt': Timestamp.now(),
          'updatedAt': Timestamp.now(),
        });

        // Link to patient_users collection
        await FirebaseFirestore.instance.collection('patient_users').doc(user.uid).set({
          'authUid': user.uid,
          'patientId': patientRef.id,
          'email': user.email,
          'linkedAt': Timestamp.now(),
          'profileComplete': true,
        });

        // Also create a copy in 'admin_patients' collection for admin oversight
        await FirebaseFirestore.instance.collection('admin_patients').add({
          'patientId': patientRef.id,
          'name': _nameController.text.trim(),
          'phone': _phoneController.text.trim(),
          'dateOfBirth': _dobController.text.trim(),
          'age': age.toString(),  // Add calculated age
          'gender': _selectedGender ?? 'Not specified',
          'bloodGroup': _selectedBloodGroup ?? 'Unknown',
          'address': _addressController.text.trim(),
          'emergencyContact': _emergencyContactController.text.trim(),
          'emergencyRelation': _emergencyRelationController.text.trim(),
          'email': user.email,
          'patientNumber': patientIdNumber,
          'registrationMethod': 'direct_registration',
          'hospitalId': null,
          'hospitalName': 'Not Assigned',
          'createdAt': Timestamp.now(),
          'updatedAt': Timestamp.now(),
        });

        if (!mounted) return;
        
        CustomSnackBarUtil.success(
          context: context,
          message: "Profile created successfully! Your Patient ID: $patientIdNumber",
          duration: const Duration(seconds: 4),
        );

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const PatientDashboard()),
        );

      } catch (e) {
        if (!mounted) return;
        CustomSnackBarUtil.error(
          context: context,
          message: e.toString(),
          duration: const Duration(seconds: 4),
        );
      } finally {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<String> _generatePatientId() async {
    final random = DateTime.now().millisecondsSinceEpoch;
    final baseId = (random % 900000 + 100000).toString(); // Always 6 digits (100000-999999)
    
    // Check if ID already exists
    final existingDoc = await FirebaseFirestore.instance
        .collection('patients')
        .where('patientId', isEqualTo: baseId)
        .limit(1)
        .get();

    if (existingDoc.docs.isEmpty) {
      return baseId;
    }

    // If ID exists, generate a new one (recursive with limit)
    return _generatePatientId();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Stack(
        children: [
          // Background gradient
          Container(
            height: MediaQuery.of(context).size.height * 0.3,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF2196F3).withOpacity(0.8),
                  const Color(0xFF64B5F6).withOpacity(0.8),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(50),
                bottomRight: Radius.circular(50),
              ),
            ),
          ),
          
          // Main content
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.person_add_rounded,
                      size: 60,
                      color: Color(0xFF2196F3),
                    ),
                  ),
                  const SizedBox(height: 20),
                  
                  Text(
                    "Complete Your Profile",
                    style: GoogleFonts.inter(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Help us create your medical record",
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 30),

                  // Profile setup card
                  Container(
                    width: 600,
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.06),
                          blurRadius: 25,
                          offset: const Offset(0, 15),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Name field
                          _buildTextField(
                            controller: _nameController,
                            label: "Full Name",
                            icon: Icons.person_outline_rounded,
                            validator: (val) => val!.isEmpty ? "Enter your name" : null,
                          ),
                          const SizedBox(height: 20),

                          // Phone field
                          _buildTextField(
                            controller: _phoneController,
                            label: "Phone Number",
                            icon: Icons.phone_outlined,
                            keyboardType: TextInputType.phone,
                            validator: (val) => val!.isEmpty ? "Enter phone number" : null,
                          ),
                          const SizedBox(height: 20),

                          // Date of Birth
                          _buildDatePickerField(
                            controller: _dobController,
                            label: "Date of Birth",
                            icon: Icons.calendar_today_outlined,
                            onTap: _selectDate,
                            validator: (val) => val!.isEmpty ? "Select DOB" : null,
                          ),
                          const SizedBox(height: 20),

                          // Gender dropdown
                          _buildDropdownField(
                            value: _selectedGender,
                            items: _genders,
                            label: "Gender",
                            icon: Icons.people_outline_rounded,
                            onChanged: (val) => setState(() => _selectedGender = val),
                          ),
                          const SizedBox(height: 20),

                          // Blood Group dropdown
                          _buildDropdownField(
                            value: _selectedBloodGroup,
                            items: _bloodGroups,
                            label: "Blood Group",
                            icon: Icons.bloodtype_outlined,
                            onChanged: (val) => setState(() => _selectedBloodGroup = val),
                          ),
                          const SizedBox(height: 20),

                          // Address
                          _buildTextField(
                            controller: _addressController,
                            label: "Address",
                            icon: Icons.location_on_outlined,
                            maxLines: 2,
                          ),
                          const SizedBox(height: 20),

                          // Emergency Contact
                          Row(
                            children: [
                              Expanded(
                                child: _buildTextField(
                                  controller: _emergencyContactController,
                                  label: "Emergency Contact",
                                  icon: Icons.emergency_outlined,
                                  keyboardType: TextInputType.phone,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildTextField(
                                  controller: _emergencyRelationController,
                                  label: "Relation",
                                  icon: Icons.family_restroom_outlined,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 35),

                          // Submit button
                          _buildSubmitButton(),
                          const SizedBox(height: 20),

                          // Skip option
                          TextButton(
                            onPressed: () {
                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(builder: (_) => const PatientLinkPage()),
                              );
                            },
                            child: Text(
                              "Skip for now - Link existing record later",
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 13,
                              ),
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
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF2563EB), size: 22),
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        labelStyle: TextStyle(color: Colors.grey.shade600, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      ),
    );
  }

  Widget _buildDatePickerField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      readOnly: true,
      onTap: onTap,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF2563EB), size: 22),
        suffixIcon: const Icon(Icons.calendar_today, color: Color(0xFF2563EB)),
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        labelStyle: TextStyle(color: Colors.grey.shade600, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      ),
    );
  }

  Widget _buildDropdownField({
    required String? value,
    required List<String> items,
    required String label,
    required IconData icon,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF2563EB), size: 22),
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        labelStyle: TextStyle(color: Colors.grey.shade600, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      ),
      items: items.map((item) => DropdownMenuItem(
        value: item,
        child: Text(item),
      )).toList(),
      onChanged: onChanged,
      validator: (val) => val == null ? "Please select" : null,
    );
  }

  Widget _buildSubmitButton() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: [
            const Color(0xFF2196F3).withOpacity(0.9),
            const Color(0xFF64B5F6).withOpacity(0.9),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2196F3).withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: _isLoading ? null : _submitProfile,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 18),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 0,
        ),
        child: _isLoading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
              )
            : const Text(
                "Create My Profile",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
      ),
    );
  }
}
