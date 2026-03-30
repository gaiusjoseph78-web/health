import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:health_connect/patient/patient_dashboard.dart';
import 'package:google_fonts/google_fonts.dart';
import 'custom_snackbar_util.dart';

enum LinkMethod { phone, patientId }

class PatientLinkPage extends StatefulWidget {
  const PatientLinkPage({super.key});

  @override
  State<PatientLinkPage> createState() => _PatientLinkPageState();
}

class _PatientLinkPageState extends State<PatientLinkPage> {
  final phoneController = TextEditingController();
  final patientIdController = TextEditingController();

  LinkMethod method = LinkMethod.phone;
  bool loading = false;

  Future<void> linkPatient() async {
    setState(() => loading = true);

    final authUid = FirebaseAuth.instance.currentUser!.uid;
    DocumentSnapshot? patientDoc;
    bool isNewPatient = false;

    try {
      // -------- LINK USING PHONE --------
      if (method == LinkMethod.phone) {
        if (phoneController.text.trim().isEmpty) {
          throw "Please enter phone number";
        }

        final query = await FirebaseFirestore.instance
            .collection('patients')
            .where('phone', isEqualTo: phoneController.text.trim())
            .get();

        if (query.docs.isEmpty) {
          // No patient found - create new patient record
          final newPatientData = await _showCreatePatientDialog();
          if (newPatientData != null) {
            patientDoc = await _createNewPatient(newPatientData, authUid);
            isNewPatient = true;
          } else {
            throw "Patient creation cancelled";
          }
        } else if (query.docs.length == 1) {
          patientDoc = query.docs.first;
        } else {
          throw "Multiple patient records found for this phone number";
        }
      }

      // -------- LINK USING PATIENT ID --------
      if (method == LinkMethod.patientId) {
        if (patientIdController.text.trim().isEmpty) {
          throw "Please enter Patient ID";
        }

        final doc = await FirebaseFirestore.instance
            .collection('patients')
            .doc(patientIdController.text.trim())
            .get();

        if (!doc.exists) {
          throw "Invalid Patient ID";
        }

        patientDoc = doc;
      }

      if (patientDoc == null) return;

      // -------- SAVE LINK (ONE TIME) --------
      await FirebaseFirestore.instance
          .collection('patient_users')
          .doc(authUid)
          .set({
            "authUid": authUid,
            "patientId": patientDoc.id,
            "linkedAt": Timestamp.now(),
          });

      CustomSnackBarUtil.success(
        context: context,
        message: isNewPatient 
            ? "New patient record created and linked successfully!" 
            : "Medical record linked successfully",
        duration: const Duration(seconds: 3),
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => PatientDashboard()),
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }

    setState(() => loading = false);
  }

  Future<Map<String, dynamic>?> _showCreatePatientDialog() {
    final nameController = TextEditingController();
    final ageController = TextEditingController();
    final emailController = TextEditingController();
    String selectedGender = 'Male';
    String selectedBloodGroup = 'O+';
    String? selectedHospitalId;
    String? selectedHospitalName;

    return showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.person_add, color: Color(0xFF2563EB)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No Patient Record Found',
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Create new patient profile',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          contentPadding: const EdgeInsets.all(24),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Enter patient details to create a new record:',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 16),
                  
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'Full Name',
                      prefixIcon: const Icon(Icons.person_outline),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  
                  TextField(
                    controller: ageController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Age',
                      prefixIcon: const Icon(Icons.cake_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedGender,
                          decoration: InputDecoration(
                            labelText: 'Gender',
                            prefixIcon: const Icon(Icons.people_outline),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'Male', child: Text('Male')),
                            DropdownMenuItem(value: 'Female', child: Text('Female')),
                            DropdownMenuItem(value: 'Other', child: Text('Other')),
                          ],
                          onChanged: (val) => setDialogState(() => selectedGender = val!),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedBloodGroup,
                          decoration: InputDecoration(
                            labelText: 'Blood Group',
                            prefixIcon: const Icon(Icons.bloodtype_outlined),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'O+', child: Text('O+')),
                            DropdownMenuItem(value: 'O-', child: Text('O-')),
                            DropdownMenuItem(value: 'A+', child: Text('A+')),
                            DropdownMenuItem(value: 'A-', child: Text('A-')),
                            DropdownMenuItem(value: 'B+', child: Text('B+')),
                            DropdownMenuItem(value: 'B-', child: Text('B-')),
                            DropdownMenuItem(value: 'AB+', child: Text('AB+')),
                            DropdownMenuItem(value: 'AB-', child: Text('AB-')),
                          ],
                          onChanged: (val) => setDialogState(() => selectedBloodGroup = val!),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  
                  TextField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Email (optional)',
                      prefixIcon: const Icon(Icons.email_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  // Hospital Selection
                  FutureBuilder<QuerySnapshot>(
                    future: FirebaseFirestore.instance
                        .collection('accounts')
                        .where('role', isEqualTo: 'hospital')
                        .where('status', isEqualTo: 'active')
                        .orderBy('hospitalName')
                        .get(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      
                      if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                        // No hospitals found - allow patient creation without hospital
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.orange.shade200),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline, color: Colors.orange.shade700, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'No hospitals available yet. Patient will be created without hospital assignment and can be assigned later.',
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        color: Colors.orange.shade800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: 'no_hospital',
                              decoration: InputDecoration(
                                labelText: 'Hospital Assignment',
                                prefixIcon: const Icon(Icons.local_hospital_outlined),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'no_hospital',
                                  child: Text('No Hospital Available'),
                                ),
                              ],
                              onChanged: null, // Disabled - just for display
                            ),
                          ],
                        );
                      }
                      
                      final hospitals = snapshot.data!.docs;
                      
                      return DropdownButtonFormField<String>(
                        initialValue: selectedHospitalId,
                        decoration: InputDecoration(
                          labelText: 'Select Hospital *',
                          prefixIcon: const Icon(Icons.local_hospital_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        hint: const Text('Choose a hospital'),
                        items: hospitals.map((doc) {
                          final data = doc.data() as Map<String, dynamic>;
                          return DropdownMenuItem(
                            value: doc.id,
                            child: Text(data['hospitalName'] ?? 'Unknown Hospital'),
                          );
                        }).toList(),
                        onChanged: (val) {
                          final hospital = hospitals.firstWhere((h) => h.id == val);
                          final data = hospital.data() as Map<String, dynamic>;
                          setDialogState(() {
                            selectedHospitalId = val;
                            selectedHospitalName = data['hospitalName'];
                          });
                        },
                        validator: (val) => val == null ? 'Required' : null,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: TextStyle(color: Colors.grey.shade700),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                if (nameController.text.isEmpty || 
                    ageController.text.isEmpty) {
                  CustomSnackBarUtil.error(
                    context: context,
                    message: 'Please fill all required fields',
                    duration: const Duration(seconds: 2),
                  );
                  return;
                }
                
                Navigator.pop(context, {
                  'name': nameController.text.trim(),
                  'age': ageController.text.trim(),
                  'gender': selectedGender,
                  'bloodGroup': selectedBloodGroup,
                  'email': emailController.text.trim(),
                  'phone': phoneController.text.trim(),
                  'hospitalId': selectedHospitalId,  // Can be null if no hospitals
                  'hospitalName': selectedHospitalName ?? 'Not Assigned',
                });
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: const Text('Create Patient'),
            ),
          ],
        ),
      ),
    );
  }

  Future<DocumentSnapshot> _createNewPatient(
    Map<String, dynamic> patientData,
    String authUid,
  ) async {
    try {
      // Generate unique 6-digit patient ID
      final random = DateTime.now().millisecondsSinceEpoch;
      final patientIdNumber = (random % 900000 + 100000).toString();
      
      // Create patient record in 'patients' collection (hospital-level)
      final patientRef = FirebaseFirestore.instance.collection('patients').doc();
      
      await patientRef.set({
        'name': patientData['name'],
        'age': patientData['age'],
        'gender': patientData['gender'],
        'bloodGroup': patientData['bloodGroup'],
        'phone': patientData['phone'],
        'email': patientData['email'],
        'hospitalId': patientData['hospitalId'],
        'hospitalName': patientData['hospitalName'],
        'patientId': patientIdNumber,
        'createdAt': Timestamp.now(),
        'updatedAt': Timestamp.now(),
      });
      
      // Also create a copy in 'admin_patients' collection for admin oversight
      // This allows admin to view ALL patients across all hospitals
      await FirebaseFirestore.instance.collection('admin_patients').add({
        'patientId': patientRef.id,
        'name': patientData['name'],
        'age': patientData['age'],
        'gender': patientData['gender'],
        'bloodGroup': patientData['bloodGroup'],
        'phone': patientData['phone'],
        'email': patientData['email'],
        'hospitalId': patientData['hospitalId'],
        'hospitalName': patientData['hospitalName'],
        'patientNumber': patientIdNumber,
        'registrationMethod': 'self_registration',
        'createdAt': Timestamp.now(),
        'updatedAt': Timestamp.now(),
      });
      
      return await patientRef.get();
    } catch (e) {
      throw Exception('Failed to create patient: ${e.toString()}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F3FF),

      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF4C1D95),
        title: const Text(
          "Link Medical Record",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),

      body: SingleChildScrollView(
        child: Center(
          child: SizedBox(
            width: 420,
            child: Card(
              elevation: 4,
              shadowColor: const Color(0xFF7C3AED).withOpacity(0.25),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // -------- TITLE --------
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF7C3AED).withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.link_rounded,
                            color: Color(0xFF7C3AED),
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Link Medical Record",
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF4C1D95),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "Connect your existing patient record or create new one",
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    
                    const Text(
                      "If no record is found for your phone number, you'll be able to create a new patient profile that will be added to the hospital's patient list.",
                      style: TextStyle(
                        color: Color(0xFF4C1D95),
                        fontSize: 13,
                        fontStyle: FontStyle.italic,
                        height: 1.4,
                      ),
                    ),
        
                    const SizedBox(height: 22),
        
                    // -------- RADIO GROUP --------
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3E8FF),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFDDD6FE)),
                      ),
                      child: RadioGroup<LinkMethod>(
                        groupValue: method,
                        onChanged: (value) {
                          setState(() => method = value!);
                        },
                        child: Column(
                          children: const [
                            RadioListTile(
                              value: LinkMethod.phone,
                              activeColor: Color(0xFF7C3AED),
                              title: Text("Link using Phone Number"),
                            ),
                            Divider(height: 1),
                            RadioListTile(
                              value: LinkMethod.patientId,
                              activeColor: Color(0xFF7C3AED),
                              title: Text("Link using Patient ID (from bill)"),
                            ),
                          ],
                        ),
                      ),
                    ),
        
                    const SizedBox(height: 18),
        
                    // -------- INPUT FIELD --------
                    if (method == LinkMethod.phone)
                      TextField(
                        controller: phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: "Phone Number",
                          filled: true,
                          fillColor: const Color(0xFFFDFBFF),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: Color(0xFF7C3AED),
                              width: 2,
                            ),
                          ),
                        ),
                      ),
        
                    if (method == LinkMethod.patientId)
                      TextField(
                        controller: patientIdController,
                        decoration: InputDecoration(
                          labelText: "Patient ID",
                          hintText: "Example: AbC123Xyz",
                          filled: true,
                          fillColor: const Color(0xFFFDFBFF),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: Color(0xFF7C3AED),
                              width: 2,
                            ),
                          ),
                        ),
                      ),
        
                    const SizedBox(height: 26),
        
                    // -------- ACTION BUTTON --------
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: loading ? null : linkPatient,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF7C3AED),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 3,
                        ),
                        child: Text(
                          loading ? "Linking..." : "Link Record",
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    
                    // -------- SKIP BUTTON --------
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(builder: (_) => PatientDashboard()),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF7C3AED),
                          side: const BorderSide(color: Color(0xFF7C3AED), width: 1.5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          "Skip - I'll link later",
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
// done need to fix