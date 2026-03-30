import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:health_connect/patient/patient_auth_page.dart';
import 'package:health_connect/patient/my_appointments_page.dart';
import 'custom_snackbar_util.dart';

class PatientProfilePage extends StatefulWidget {
  final String patientId;

  const PatientProfilePage({super.key, required this.patientId});

  @override
  State<PatientProfilePage> createState() => _PatientProfilePageState();
}

class _PatientProfilePageState extends State<PatientProfilePage> {
  Map<String, dynamic>? patientData;
  bool isLoading = true;

  // Controllers for editing
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _dobController = TextEditingController();
  final TextEditingController _emergencyContactController = TextEditingController();
  final TextEditingController _emergencyRelationController = TextEditingController();
  String _selectedGender = '';
  String _selectedBloodGroup = '';
  String _patientId = '';

  final List<String> _genders = ['Male', 'Female', 'Other', 'Prefer not to say'];
  final List<String> _bloodGroups = [
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
    'O+',
    'O-',
    'Unknown',
  ];

  @override
  void initState() {
    super.initState();
    _loadPatientData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _ageController.dispose();
    _dobController.dispose();
    _emergencyContactController.dispose();
    _emergencyRelationController.dispose();
    super.dispose();
  }

  /// Calculate age from date of birth (DD/MM/YYYY format)
  int _calculateAgeFromDob(String dob) {
    if (dob.isEmpty) return 0;
    
    try {
      final parts = dob.split('/');
      if (parts.length != 3) return 0;
      
      final day = int.parse(parts[0]);
      final month = int.parse(parts[1]);
      final year = int.parse(parts[2]);
      
      final birthDate = DateTime(year, month, day);
      final today = DateTime.now();
      
      int age = today.year - birthDate.year;
      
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

  Future<void> _loadPatientData() async {
    if (!mounted) return;

    setState(() => isLoading = true);

    try {
      final doc = await FirebaseFirestore.instance
          .collection('patient_users')
          .where('patientId', isEqualTo: widget.patientId)
          .limit(1)
          .get();

      if (mounted) {
        if (doc.docs.isNotEmpty) {
          final data = doc.docs.first.data();
          
          // Get the actual patient document from 'patients' collection to get all details
          final patientDocId = data['patientId'] as String?;
          Map<String, dynamic>? fullPatientData;
          
          if (patientDocId != null) {
            final patientDoc = await FirebaseFirestore.instance
                .collection('patients')
                .doc(patientDocId)
                .get();
            if (patientDoc.exists) {
              fullPatientData = patientDoc.data();
            }
          }
          
          setState(() {
            patientData = {...data, ...?fullPatientData};
            // Initialize controllers with current data
            _nameController.text = data['name'] ?? fullPatientData?['name'] ?? '';
            _emailController.text = data['email'] ?? '';
            _phoneController.text = data['phone'] ?? fullPatientData?['phone'] ?? '';
            _addressController.text = data['address'] ?? fullPatientData?['address'] ?? '';
            
            // Calculate age from date of birth if age is not stored
            final dob = fullPatientData?['dateOfBirth'] ?? '';
            final storedAge = fullPatientData?['age'];
            _ageController.text = storedAge?.toString() ?? (dob.isNotEmpty ? _calculateAgeFromDob(dob).toString() : '');
            
            _dobController.text = dob;
            _selectedGender = data['gender'] ?? fullPatientData?['gender'] ?? '';
            _selectedBloodGroup = data['bloodGroup'] ?? fullPatientData?['bloodGroup'] ?? '';
            _patientId = fullPatientData?['patientId'] ?? widget.patientId;
            _emergencyContactController.text = fullPatientData?['emergencyContact'] ?? '';
            _emergencyRelationController.text = fullPatientData?['emergencyRelation'] ?? '';
            isLoading = false;
          });
        } else {
          setState(() => isLoading = false);
        }
      }
    } catch (e) {
      print('Error loading patient data: $e');
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<void> _deleteProfile() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 48),
        title: const Text(
          'Delete Account?',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'This action cannot be undone. All your data including appointments, medical records, and consent will be permanently deleted.',
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        setState(() => isLoading = true);
        
        // Delete user data from Firestore
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          await FirebaseFirestore.instance.collection('patients').doc(_patientId).delete();
          await FirebaseFirestore.instance.collection('patient_users').where('patientId', isEqualTo: _patientId).limit(1).get().then((snapshot) {
            for (var doc in snapshot.docs) {
              doc.reference.delete();
            }
          });
          
          // Delete auth account
          await user.delete();
          
          if (mounted) {
            CustomSnackBarUtil.success(
              context: context,
              message: 'Account deleted successfully',
            );
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (_) => const PatientAuthPage()),
              (route) => false,
            );
          }
        }
      } catch (e) {
        print('Error deleting profile: $e');
        if (mounted) {
          CustomSnackBarUtil.error(
            context: context,
            message: 'Error deleting account: ${e.toString()}',
          );
          setState(() => isLoading = false);
        }
      }
    }
  }

  Future<void> _launchURL(String url) async {
    // Show a dialog with the URL since we can't launch external URLs without url_launcher
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Opening Link'),
        content: Text('This will open: $url\n\nPlease visit this URL in your browser.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF2563EB)))
          : patientData == null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.person_outline_rounded, size: 80, color: Colors.grey.shade400),
                  const SizedBox(height: 24),
                  Text('Profile not found', style: TextStyle(color: Colors.grey.shade600, fontSize: 18, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Go Back'),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadPatientData,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  // Profile Content
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(height: 90,),
                          // Compact Profile Header
                          _buildCompactHeader(),
                          
                          const SizedBox(height: 24),
                          
                          // Menu Sections
                          _buildSectionTitle('ACCOUNT'),
                          const SizedBox(height: 12),
                          
                          _buildMenuItem(
                            icon: Icons.person_outline_rounded,
                            title: 'My Profile',
                            subtitle: 'Manage your personal information',
                            color: const Color(0xFF2563EB),
                            onTap: () => _showProfileDetails(),
                          ),
                          
                          _buildMenuItem(
                            icon: Icons.calendar_today_rounded,
                            title: 'My Appointments',
                            subtitle: 'View and manage your upcoming appointments',
                            color: const Color(0xFF8B5CF6),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => MyAppointmentsPage(patientId: widget.patientId),
                                ),
                              ).then((_) {
                                // Refresh profile data when coming back
                                _loadPatientData();
                              });
                            },
                          ),
                          
                          _buildMenuItem(
                            icon: Icons.help_outline_rounded,
                            title: 'Help and Support',
                            subtitle: 'Get help and support',
                            color: const Color(0xFF10B981),
                            onTap: () => _showHelpSupport(),
                          ),
                          
                          const SizedBox(height: 24),
                          
                          _buildSectionTitle('LEGAL'),
                          const SizedBox(height: 12),
                          
                          _buildMenuItem(
                            icon: Icons.description_outlined,
                            title: 'Terms and Conditions',
                            subtitle: 'Read our terms of service',
                            color: const Color(0xFF3B82F6),
                            onTap: () => _launchURL('https://healthconnect.com/terms'),
                          ),
                          
                          _buildMenuItem(
                            icon: Icons.privacy_tip_outlined,
                            title: 'Privacy Policy',
                            subtitle: 'Learn how we protect your data',
                            color: const Color(0xFF8B5CF6),
                            onTap: () => _launchURL('https://healthconnect.com/privacy'),
                          ),
                          
                          const SizedBox(height: 24),
                          
                          _buildSectionTitle('DANGER ZONE'),
                          const SizedBox(height: 12),
                          
                          _buildDangerMenuItem(
                            icon: Icons.delete_outline_rounded,
                            title: 'Delete Account',
                            subtitle: 'Permanently delete your account',
                            onTap: _deleteProfile,
                          ),
                          
                          const SizedBox(height: 16),
                          
                          // Logout Button
                          Container(
                            width: double.infinity,
                            height: 56,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Colors.red.shade500, Colors.red.shade600],
                              ),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.red.withOpacity(0.3),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              onPressed: () => _logout(),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shadowColor: Colors.transparent,
                                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 0.3),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.logout_rounded, size: 22),
                                  SizedBox(width: 12),
                                  Text('Logout'),
                                ],
                              ),
                            ),
                          ),
                          
                          const SizedBox(height: 70),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildCompactHeader() {
    final name = patientData?['name'] ?? 'Patient';
    final email = patientData?['email'] ?? '';
    final initial = name.toString().isNotEmpty ? name.toString()[0].toUpperCase() : 'P';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [const Color(0xFF2196F3).withOpacity(0.8),
                        const Color(0xFF64B5F6).withOpacity(0.8),]),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2563EB).withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.5), width: 2),
            ),
            child: Center(child: Text(initial, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)))),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                const SizedBox(height: 4),
                if (email.isNotEmpty)
                  Text(email, style: TextStyle(fontSize: 13, color: Colors.white.withOpacity(0.9)), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit, color: Colors.white),
            onPressed: () => _showProfileDetails(),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey.shade500, letterSpacing: 0.5),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.15), width: 1.5),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF1E293B))),
                      const SizedBox(height: 2),
                      Text(subtitle, style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400, size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDangerMenuItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.red.withOpacity(0.2), width: 1.5),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: Colors.red, size: 22),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF1E293B))),
                      const SizedBox(height: 2),
                      Text(subtitle, style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400, size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showProfileDetails() {
    // Update controllers with current patient data before showing
    final name = patientData?['name'] ?? '';
    final email = patientData?['email'] ?? '';
    final phone = patientData?['phone'] ?? '';
    final address = patientData?['address'] ?? '';
    final age = patientData?['age'];
    final gender = patientData?['gender'] ?? '';
    final bloodGroup = patientData?['bloodGroup'] ?? '';
    
    // Store original values for comparison
    String originalName = name;
    String originalEmail = email;
    String originalPhone = phone;
    String originalAddress = address;
    String originalAge = age?.toString() ?? '';
    String originalGender = gender;
    String originalBloodGroup = bloodGroup;
    
    _nameController.text = name;
    _emailController.text = email;
    _phoneController.text = phone;
    _addressController.text = address;
    _ageController.text = age?.toString() ?? '';
    _selectedGender = gender;
    _selectedBloodGroup = bloodGroup;
    
    bool isEditing = false;
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => DraggableScrollableSheet(
          initialChildSize: 0.9,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          builder: (_, controller) => Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Row(
                    children: [
                      const Text('My Profile', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      const Spacer(),
                      if (!isEditing)
                        IconButton(
                          icon: const Icon(Icons.edit_rounded, color: Color(0xFF2563EB)),
                          onPressed: () {
                            setModalState(() {
                              isEditing = true;
                            });
                          },
                          tooltip: 'Edit Profile',
                        )
                      else
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(context),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: SingleChildScrollView(
                    controller: controller,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        if (isEditing) ...[
                          _buildEditableField('Name', _nameController.text, Icons.person_outline_rounded, (value) => setModalState(() => _nameController.text = value)),
                          const SizedBox(height: 16),
                          _buildEditableField('Email', _emailController.text, Icons.email_outlined, (value) => setModalState(() => _emailController.text = value)),
                          const SizedBox(height: 16),
                          _buildEditableField('Phone', _phoneController.text, Icons.phone_rounded, (value) => setModalState(() => _phoneController.text = value)),
                          const SizedBox(height: 16),
                          _buildEditableField('Address', _addressController.text, Icons.location_on_outlined, (value) => setModalState(() => _addressController.text = value)),
                          const SizedBox(height: 16),
                          _buildEditableField('Age', _ageController.text, Icons.calendar_today_outlined, (value) => setModalState(() => _ageController.text = value)),
                          const SizedBox(height: 16),
                          _buildDropdownField('Gender', _selectedGender.isEmpty ? null : _selectedGender, _genders, Icons.people_outline_rounded, (value) => setModalState(() => _selectedGender = value ?? '')),
                          const SizedBox(height: 16),
                          _buildDropdownField('Blood Group', _selectedBloodGroup.isEmpty ? null : _selectedBloodGroup, _bloodGroups, Icons.bloodtype_rounded, (value) => setModalState(() => _selectedBloodGroup = value ?? '')),
                          const SizedBox(height: 32),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () {
                                    // Reset to original values
                                    setModalState(() {
                                      _nameController.text = originalName;
                                      _emailController.text = originalEmail;
                                      _phoneController.text = originalPhone;
                                      _addressController.text = originalAddress;
                                      _ageController.text = originalAge;
                                      _selectedGender = originalGender;
                                      _selectedBloodGroup = originalBloodGroup;
                                      isEditing = false;
                                    });
                                  },
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF2563EB),
                                    side: const BorderSide(color: Color(0xFF2563EB)),
                                    minimumSize: const Size(0, 56),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  ),
                                  child: const Text('Cancel', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () {
                                    Navigator.pop(context);
                                    _saveProfile();
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF2563EB),
                                    minimumSize: const Size(0, 56),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  ),
                                  child: const Text('Save Changes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                                ),
                              ),
                            ],
                          ),
                        ] else ...[
                          // Read-only view
                          _buildReadOnlyField('Name', _nameController.text, Icons.person_outline_rounded),
                          const SizedBox(height: 16),
                          _buildReadOnlyField('Email', _emailController.text, Icons.email_outlined),
                          const SizedBox(height: 16),
                          _buildReadOnlyField('Phone', _phoneController.text, Icons.phone_rounded),
                          const SizedBox(height: 16),
                          _buildReadOnlyField('Address', _addressController.text, Icons.location_on_outlined),
                          const SizedBox(height: 16),
                          _buildReadOnlyField('Age', _ageController.text, Icons.calendar_today_outlined),
                          const SizedBox(height: 16),
                          _buildReadOnlyField('Gender', _selectedGender.isEmpty ? 'Not specified' : _selectedGender, Icons.people_outline_rounded),
                          const SizedBox(height: 16),
                          _buildReadOnlyField('Blood Group', _selectedBloodGroup.isEmpty ? 'Not specified' : _selectedBloodGroup, Icons.bloodtype_rounded),
                          const SizedBox(height: 32),
                          const Text(
                            'Tap the edit icon above to modify your profile information',
                            style: TextStyle(fontSize: 13, color: Colors.grey, fontStyle: FontStyle.italic),
                            textAlign: TextAlign.center,
                          ),
                        ],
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

  Widget _buildReadOnlyField(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF2563EB), size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: Color(0xFF1E293B)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditableField(String label, String value, IconData icon, Function(String) onChanged) {
    return TextField(
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF2563EB)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(borderSide: const BorderSide(color: Color(0xFF2563EB), width: 2), borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildDropdownField(String label, String? value, List<String> items, IconData icon, Function(String?) onChanged) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF2563EB)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(borderSide: const BorderSide(color: Color(0xFF2563EB), width: 2), borderRadius: BorderRadius.circular(12)),
      ),
      items: items.map((item) => DropdownMenuItem(value: item, child: Text(item))).toList(),
      onChanged: onChanged,
    );
  }

  void _showHelpSupport() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 24),
            const Icon(Icons.support_agent_rounded, size: 48, color: Color(0xFF10B981)),
            const SizedBox(height: 16),
            const Text('Help and Support', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('We\'re here to help!', style: TextStyle(color: Colors.grey.shade600)),
            const SizedBox(height: 24),
            ListTile(
              leading: const Icon(Icons.email_outlined, color: Color(0xFF2563EB)),
              title: const Text('Email Support'),
              subtitle: const Text('support@healthconnect.com'),
              onTap: () {},
            ),
            ListTile(
              leading: const Icon(Icons.phone_rounded, color: Color(0xFF2563EB)),
              title: const Text('Call Us'),
              subtitle: const Text('+1 234 567 8900'),
              onTap: () {},
            ),
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFF2563EB)),
              title: const Text('Live Chat'),
              subtitle: const Text('Chat with our team'),
              onTap: () {},
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Logout', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const PatientAuthPage()),
          (route) => false,
        );
      }
    }
  }

  Future<void> _saveProfile() async {
    if (!mounted) return;

    // Validate inputs
    if (_nameController.text.trim().isEmpty) {
      CustomSnackBarUtil.error(
        context: context,
        message: 'Please enter your name',
        duration: const Duration(seconds: 2),
      );
      return;
    }

    if (_phoneController.text.trim().isEmpty) {
      CustomSnackBarUtil.error(
        context: context,
        message: 'Please enter your phone number',
        duration: const Duration(seconds: 2),
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      // Get the document ID from patient_users collection
      final querySnapshot = await FirebaseFirestore.instance
          .collection('patient_users')
          .where('patientId', isEqualTo: widget.patientId)
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        final docId = querySnapshot.docs.first.id;

        await FirebaseFirestore.instance
            .collection('patient_users')
            .doc(docId)
            .update({
              'name': _nameController.text.trim(),
              'email': _emailController.text.trim(),
              'phone': _phoneController.text.trim(),
              'address': _addressController.text.trim(),
              'gender': _selectedGender,
              'bloodGroup': _selectedBloodGroup,
            });

        // Update patients collection with all details
        final patientDocId = _patientId.isNotEmpty ? _patientId : widget.patientId;
        final patientDocRef = FirebaseFirestore.instance
            .collection('patients')
            .doc(patientDocId);
        
        final patientDoc = await patientDocRef.get();
        if (patientDoc.exists) {
          await patientDocRef.update({
            'name': _nameController.text.trim(),
            'phone': _phoneController.text.trim(),
            'dateOfBirth': _dobController.text.trim(),
            'gender': _selectedGender,
            'bloodGroup': _selectedBloodGroup,
            'address': _addressController.text.trim(),
            'age': int.tryParse(_ageController.text),
            'emergencyContact': _emergencyContactController.text.trim(),
            'emergencyRelation': _emergencyRelationController.text.trim(),
            'updatedAt': Timestamp.now(),
          });
        }

        // Also update admin_patients collection to keep data in sync
        final adminPatientsQuery = await FirebaseFirestore.instance
            .collection('admin_patients')
            .where('patientId', isEqualTo: patientDocId)
            .limit(1)
            .get();

        if (adminPatientsQuery.docs.isNotEmpty) {
          await adminPatientsQuery.docs.first.reference.update({
            'name': _nameController.text.trim(),
            'phone': _phoneController.text.trim(),
            'dateOfBirth': _dobController.text.trim(),
            'gender': _selectedGender,
            'bloodGroup': _selectedBloodGroup,
            'address': _addressController.text.trim(),
            'age': int.tryParse(_ageController.text),
            'emergencyContact': _emergencyContactController.text.trim(),
            'emergencyRelation': _emergencyRelationController.text.trim(),
            'updatedAt': Timestamp.now(),
          });
        }

        if (mounted) {
          setState(() {
            isLoading = false;
            patientData = {
              ...patientData!,
              'name': _nameController.text.trim(),
              'email': _emailController.text.trim(),
              'phone': _phoneController.text.trim(),
              'address': _addressController.text.trim(),
              'gender': _selectedGender,
              'bloodGroup': _selectedBloodGroup,
              'dateOfBirth': _dobController.text.trim(),
              'emergencyContact': _emergencyContactController.text.trim(),
              'emergencyRelation': _emergencyRelationController.text.trim(),
            };
          });

          CustomSnackBarUtil.success(
            context: context,
            message: 'Profile updated successfully!',
            duration: const Duration(seconds: 3),
          );
        }
      }
    } catch (e) {
      print('Error updating profile: $e');
      if (mounted) {
        setState(() => isLoading = false);
        CustomSnackBarUtil.error(
          context: context,
          message: 'Error updating profile: $e',
          duration: const Duration(seconds: 4),
        );
      }
    }
  }
}


