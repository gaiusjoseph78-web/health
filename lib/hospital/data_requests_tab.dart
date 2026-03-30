import 'dart:math';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class DataRequestsTab extends StatefulWidget {
  const DataRequestsTab({super.key});

  @override
  State<DataRequestsTab> createState() => _DataRequestsTabState();
}

class _DataRequestsTabState extends State<DataRequestsTab> {
  final patientIdController = TextEditingController();
  String? selectedHospitalId;
  bool loading = false;
  String? generatedOtp;
  
  // Tab controller for request types
  String _selectedTab = 'outgoing'; // 'incoming' or 'outgoing'

  // -------- OTP GENERATOR --------
  String _generateOtp() {
    final random = Random();
    return (100000 + random.nextInt(900000)).toString();
  }

  // -------- CREATE DATA REQUEST --------
  Future<void> createRequest() async {
    if (patientIdController.text.trim().isEmpty || selectedHospitalId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Fill all fields")));
      return;
    }

    setState(() => loading = true);

    try {
      final hospitalId = FirebaseAuth.instance.currentUser!.uid;

      final hospitalDoc = await FirebaseFirestore.instance
          .collection('accounts')
          .doc(hospitalId)
          .get();

      final String hospitalName = hospitalDoc['hospitalName'];
      final String sealSignBase64 = hospitalDoc['sealSignBase64'];

      final otp = _generateOtp();

      await FirebaseFirestore.instance.collection('data_requests').add({
        "fromHospitalId": hospitalId,
        "fromHospitalName": hospitalName,
        "toHospitalId": selectedHospitalId,
        "patientId": patientIdController.text.trim(),
        "otp": otp,
        "sealSignBase64": sealSignBase64,
        "status": "pending",
        "createdAt": Timestamp.now(),
      });

      setState(() {
        generatedOtp = otp;
        patientIdController.clear();
        selectedHospitalId = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Data request created successfully")),
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }

    setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ================= HEADER =================
          const Text(
            "Data Sharing Requests",
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text(
            "Manage patient data sharing requests between hospitals.",
            style: TextStyle(color: Colors.grey),
          ),

          const SizedBox(height: 28),
          
          // Tab Selector
          Container(
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedTab = 'outgoing'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _selectedTab == 'outgoing' 
                            ? const Color(0xFF2563EB) 
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          "Outgoing Requests",
                          style: TextStyle(
                            color: _selectedTab == 'outgoing' 
                                ? Colors.white 
                                : Colors.grey,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedTab = 'incoming'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _selectedTab == 'incoming' 
                            ? const Color(0xFF2563EB) 
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          "Incoming Requests",
                          style: TextStyle(
                            color: _selectedTab == 'incoming' 
                                ? Colors.white 
                                : Colors.grey,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Show content based on selected tab
          if (_selectedTab == 'outgoing') ...[
            _buildOutgoingRequestsForm(),
            const SizedBox(height: 32),
            _buildOutgoingRequestsList(),
          ] else ...[
            _buildIncomingRequestsList(),
          ],
        ],
      ),
    );
  }
  
  Widget _buildOutgoingRequestsForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ================= FORM CARD =================
        Card(
          elevation: 3,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                // -------- PATIENT ID --------
                TextField(
                  controller: patientIdController,
                  decoration: InputDecoration(
                    labelText: "Patient ID",
                    hintText: "Enter Patient ID from bill",
                    prefixIcon: const Icon(
                      Icons.badge,
                      color: Color(0xFF2563EB),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // -------- HOSPITAL DROPDOWN --------
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('accounts')
                      .where('role', isEqualTo: 'hospital')
                      .where('approved', isEqualTo: true)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const LinearProgressIndicator();
                    }

                    final hospitals = snapshot.data!.docs;
                    final currentHospitalId = FirebaseAuth.instance.currentUser!.uid;

                    // Filter out the current hospital from the list
                    final filteredHospitals = hospitals
                        .where((doc) => doc.id != currentHospitalId)
                        .toList();

                    return DropdownButtonFormField<String>(
                      initialValue: selectedHospitalId,
                      hint: const Text("Select target hospital"),
                      decoration: InputDecoration(
                        labelText: "Select Target Hospital",
                        prefixIcon: const Icon(
                          Icons.local_hospital,
                          color: Color(0xFF2563EB),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: filteredHospitals.map((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        return DropdownMenuItem<String>(
                          value: doc.id,
                          child: Text(data['hospitalName'] ?? doc.id),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() => selectedHospitalId = value);
                      },
                    );
                  },
                ),

                const SizedBox(height: 28),

                // -------- CREATE BUTTON --------
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: loading ? null : createRequest,
                    icon: const Icon(Icons.vpn_key),
                    label: Text(
                      loading
                          ? "Creating Request..."
                          : "Generate OTP & Request Consent",
                      style: const TextStyle(color: Colors.white),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 24),

        // ================= OTP DISPLAY =================
        if (generatedOtp != null)
          Card(
            elevation: 3,
            color: const Color(0xFFDBEAFE),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Generated OTP",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Text(
                      generatedOtp!,
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 3,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    "Share this OTP securely with the patient to confirm consent.",
                    style: TextStyle(color: Colors.grey),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
  
  Widget _buildOutgoingRequestsList() {
    final hospitalId = FirebaseAuth.instance.currentUser!.uid;
    
    print('DEBUG: Fetching outgoing requests for hospital: $hospitalId');
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Recent Outgoing Requests",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('data_requests')
              .where('fromHospitalId', isEqualTo: hospitalId)
              .orderBy('createdAt', descending: true)
              .limit(10)
              .snapshots(),
          builder: (context, snapshot) {
            print('DEBUG: Snapshot data: ${snapshot.hasData}, error: ${snapshot.error}');
            
            if (!snapshot.hasData) {
              if (snapshot.hasError) {
                print('DEBUG: Error fetching data: ${snapshot.error}');
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(Icons.error_outline, size: 48, color: Colors.red.shade300),
                        const SizedBox(height: 16),
                        Text(
                          'Error loading requests',
                          style: TextStyle(color: Colors.red.shade700, fontSize: 16),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${snapshot.error}',
                          style: const TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return const Center(child: CircularProgressIndicator());
            }

            final requests = snapshot.data!.docs;
            print('DEBUG: Found ${requests.length} outgoing requests');

            if (requests.isEmpty) {
              return Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    children: [
                      Icon(Icons.inbox_outlined, size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 16),
                      Text(
                        "No outgoing requests yet",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "Create a request to share patient data with other hospitals",
                        style: TextStyle(color: Colors.grey, fontSize: 13),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            }

            return ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: requests.length,
              itemBuilder: (context, index) {
                final data = requests[index].data() as Map<String, dynamic>;
                return _RequestCard(
                  patientId: data['patientId'],
                  hospitalName: data['toHospitalName'] ?? data['toHospitalId'],
                  status: data['status'],
                  createdAt: data['createdAt'],
                  otp: data['otp'],
                  isOutgoing: true,
                );
              },
            );
          },
        ),
      ],
    );
  }
  
  Widget _buildIncomingRequestsList() {
    final hospitalId = FirebaseAuth.instance.currentUser!.uid;
    
    print('DEBUG: Fetching incoming requests for hospital: $hospitalId');
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Incoming Data Requests",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        const Text(
          "Requests from other hospitals for your patient records",
          style: TextStyle(color: Colors.grey, fontSize: 13),
        ),
        const SizedBox(height: 16),
        
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('data_requests')
              .where('toHospitalId', isEqualTo: hospitalId)
              .orderBy('createdAt', descending: true)
              .limit(10)
              .snapshots(),
          builder: (context, snapshot) {
            print('DEBUG: Incoming snapshot data: ${snapshot.hasData}, error: ${snapshot.error}');
            
            if (!snapshot.hasData) {
              if (snapshot.hasError) {
                print('DEBUG: Error fetching incoming data: ${snapshot.error}');
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(Icons.error_outline, size: 48, color: Colors.red.shade300),
                        const SizedBox(height: 16),
                        Text(
                          'Error loading requests',
                          style: TextStyle(color: Colors.red.shade700, fontSize: 16),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${snapshot.error}',
                          style: const TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return const Center(child: CircularProgressIndicator());
            }

            final requests = snapshot.data!.docs;
            print('DEBUG: Found ${requests.length} incoming requests');

            if (requests.isEmpty) {
              return Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    children: [
                      Icon(Icons.inbox_outlined, size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 16),
                      Text(
                        "No incoming requests",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "When other hospitals request patient data, you'll see them here",
                        style: TextStyle(color: Colors.grey, fontSize: 13),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            }

            return ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: requests.length,
              itemBuilder: (context, index) {
                final data = requests[index].data() as Map<String, dynamic>;
                return _RequestCard(
                  patientId: data['patientId'],
                  hospitalName: data['fromHospitalName'] ?? data['fromHospitalId'],
                  status: data['status'],
                  createdAt: data['createdAt'],
                  otp: data['otp'],
                  isOutgoing: false,
                );
              },
            );
          },
        ),
      ],
    );
  }
}

// =======================================================
// ================= REQUEST CARD =========================
// =======================================================

class _RequestCard extends StatelessWidget {
  final String patientId;
  final String hospitalName;
  final String status;
  final Timestamp createdAt;
  final String otp;
  final bool isOutgoing;

  const _RequestCard({
    required this.patientId,
    required this.hospitalName,
    required this.status,
    required this.createdAt,
    required this.otp,
    required this.isOutgoing,
  });

  String _formatDate(Timestamp timestamp) {
    final date = timestamp.toDate();
    return "${date.day}-${date.month}-${date.year} "
        "${date.hour}:${date.minute.toString().padLeft(2, '0')}";
  }

  Color _getStatusColor() {
    switch (status.toLowerCase()) {
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'pending':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Patient ID: $patientId",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isOutgoing 
                            ? "Requested to: $hospitalName"
                            : "Requested from: $hospitalName",
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _getStatusColor().withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _getStatusColor()),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: TextStyle(
                      color: _getStatusColor(),
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.access_time, size: 14, color: Colors.grey),
                const SizedBox(width: 4),
                Text(
                  _formatDate(createdAt),
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                if (isOutgoing && status == 'pending') ...[
                  const SizedBox(width: 16),
                  Icon(Icons.vpn_key, size: 14, color: Colors.purple.shade700),
                  const SizedBox(width: 4),
                  Text(
                    "OTP: $otp",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.purple.shade700,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
