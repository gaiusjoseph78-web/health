import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class HospitalRadiologyAssignmentPage extends StatefulWidget {
  final String hospitalId;

  const HospitalRadiologyAssignmentPage({
    super.key,
    required this.hospitalId,
  });

  @override
  State<HospitalRadiologyAssignmentPage> createState() => _HospitalRadiologyAssignmentPageState();
}

class _HospitalRadiologyAssignmentPageState extends State<HospitalRadiologyAssignmentPage> {
  String filterStatus = 'unassigned'; // unassigned, all, pending, confirmed, completed, cancelled

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Assign Radiology',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        centerTitle: true,
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.filter_list, color: Color(0xFF0D719C)),
            onSelected: (value) {
              setState(() {
                filterStatus = value;
              });
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'unassigned', child: Text('Unassigned')),
              const PopupMenuItem(value: 'all', child: Text('All Bookings')),
              const PopupMenuItem(value: 'pending', child: Text('Pending')),
              const PopupMenuItem(value: 'confirmed', child: Text('Confirmed')),
              const PopupMenuItem(value: 'completed', child: Text('Completed')),
              const PopupMenuItem(value: 'cancelled', child: Text('Cancelled')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Stats Cards
          _buildStatsSection(),
          
          const SizedBox(height: 16),
          
          // Info Banner
          _buildInfoBanner(),
          
          const SizedBox(height: 16),
          
          // Unassigned Bookings List
          Expanded(
            child: _buildUnassignedBookingsList(),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsSection() {
    return FutureBuilder<QuerySnapshot>(
      future: FirebaseFirestore.instance
          .collection('radiology_appointments')
          .where('status', isEqualTo: 'pending')
          .get(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const SizedBox.shrink();
        }

        final bookings = snapshot.data!.docs;
        
        // Safely check hospitalId field existence
        final unassigned = bookings.where((b) {
          final data = b.data() as Map<String, dynamic>;
          if (!data.containsKey('hospitalId')) return true;
          final hospitalId = data['hospitalId'];
          return hospitalId == null || hospitalId.toString().isEmpty;
        }).length;
        
        final assigned = bookings.where((b) {
          final data = b.data() as Map<String, dynamic>;
          if (!data.containsKey('hospitalId')) return false;
          final hospitalId = data['hospitalId'];
          return hospitalId != null && hospitalId.toString().isNotEmpty;
        }).length;

        return Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(child: _buildStatCard('Unassigned', unassigned.toString(), Colors.orange)),
              const SizedBox(width: 12),
              Expanded(child: _buildStatCard('Assigned', assigned.toString(), const Color(0xFF2563EB))),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatCard(String label, String count, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            count,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoBanner() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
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
              Icons.assignment_add,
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
                  'Assign to Your Hospital',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0D719C),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Review and assign unassigned radiology bookings to your hospital',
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
    );
  }

  Widget _buildUnassignedBookingsList() {
    Query query = FirebaseFirestore.instance
        .collection('radiology_appointments')
        .orderBy('createdAt', descending: true);

    if (filterStatus == 'unassigned') {
      // Get all pending and filter client-side
    } else if (filterStatus != 'all') {
      query = query.where('status', isEqualTo: filterStatus);
    }

    return StreamBuilder<QuerySnapshot>(
      stream: query.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.event_available_outlined,
                  size: 80,
                  color: Colors.grey.shade300,
                ),
                const SizedBox(height: 16),
                Text(
                  filterStatus == 'unassigned' 
                      ? 'No unassigned bookings'
                      : 'No radiology bookings yet',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          );
        }

        final bookings = snapshot.data!.docs;

        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: bookings.length,
          itemBuilder: (context, index) {
            final booking = bookings[index].data() as Map<String, dynamic>;
            final bookingId = bookings[index].id;
            
            // Filter for unassigned if that's the view
            if (filterStatus == 'unassigned') {
              // Check if hospitalId field exists and is not empty
              if (booking.containsKey('hospitalId')) {
                final hospitalId = booking['hospitalId'];
                if (hospitalId != null && hospitalId.toString().isNotEmpty) {
                  return const SizedBox.shrink();
                }
              } else {
                // Field doesn't exist, treat as unassigned
              }
            }
            
            return _buildBookingCard(booking, bookingId);
          },
        );
      },
    );
  }

  Widget _buildBookingCard(Map<String, dynamic> booking, String bookingId) {
    final patientId = booking['patientId'];
    final scanType = booking['scanType'];
    final bodyPart = booking['bodyPart'];
    final date = (booking['date'] as Timestamp).toDate();
    final time = booking['time'];
    final status = booking['status'];
    final notes = booking['notes'] ?? '';

    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance.collection('patients').doc(patientId).get(),
      builder: (context, patientSnapshot) {
        final patientName = patientSnapshot.hasData 
            ? patientSnapshot.data!['name'] ?? 'Patient' 
            : 'Unknown Patient';

        return Card(
          margin: const EdgeInsets.only(bottom: 16),
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF0D719C).withOpacity(0.05),
                  Colors.transparent
                ],
              ),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with patient name
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            patientName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$scanType - $bodyPart',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.orange, width: 1),
                      ),
                      child: const Text(
                        'UNASSIGNED',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.orange,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Date and Time
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today, size: 16, color: Color(0xFF0D719C)),
                          const SizedBox(width: 8),
                          Text(
                            DateFormat('EEE, MMM d, yyyy').format(date),
                            style: const TextStyle(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Row(
                        children: [
                          const Icon(Icons.access_time, size: 16, color: Color(0xFF0D719C)),
                          const SizedBox(width: 8),
                          Text(
                            time,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Notes if available
                if (notes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Notes: $notes',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 16),

                // Assign Button
                ElevatedButton(
                  onPressed: () => _assignToHospital(bookingId),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D719C),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Assign to My Hospital',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _assignToHospital(String bookingId) async {
    try {
      await FirebaseFirestore.instance
          .collection('radiology_appointments')
          .doc(bookingId)
          .update({
        'hospitalId': widget.hospitalId,
        'hospitalName': 'Your Hospital', // Will be updated with actual name
        'status': 'pending',
        'assignedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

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
              Text('Assigned!'),
            ],
          ),
          content: const Text('This radiology booking has been assigned to your hospital. You can now manage it in the Radiology Bookings page.'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).pop(true);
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
          content: Text('Error assigning booking: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}
