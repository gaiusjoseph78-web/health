import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class FixHospitalStatusPage extends StatelessWidget {
  const FixHospitalStatusPage({super.key});

  Future<void> _fixHospitalStatuses() async {
    print('🔧 Starting hospital status fix...');

    try {
      // Get all approved hospitals
      final approvedHospitals = await FirebaseFirestore.instance
          .collection('accounts')
          .where('role', isEqualTo: 'hospital')
          .where('approved', isEqualTo: true)
          .get();

      print('📊 Found ${approvedHospitals.docs.length} approved hospitals');

      int fixed = 0;
      for (var doc in approvedHospitals.docs) {
        final data = doc.data();
        final currentStatus = data['status'];

        if (currentStatus != 'active') {
          print(
            '🔄 Updating ${data['hospitalName']} - status was: $currentStatus',
          );

          await doc.reference.update({
            'status': 'active',
            'updatedAt': FieldValue.serverTimestamp(),
          });

          fixed++;
        } else {
          print('✅ ${data['hospitalName']} already has status: active');
        }
      }

      print('✅ Fixed $fixed hospitals');

      // Also check for hospitals with status 'active' but not approved
      final activeHospitals = await FirebaseFirestore.instance
          .collection('accounts')
          .where('role', isEqualTo: 'hospital')
          .where('status', isEqualTo: 'active')
          .get();

      print('📊 Found ${activeHospitals.docs.length} active hospitals');

      for (var doc in activeHospitals.docs) {
        final data = doc.data();
        final approved = data['approved'];

        if (approved != true) {
          print(
            '⚠️  ${data['hospitalName']} has status active but approved: $approved',
          );
        }
      }
    } catch (e) {
      print('❌ Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fix Hospital Status')),
      body: Center(
        child: ElevatedButton(
          onPressed: _fixHospitalStatuses,
          child: const Text('Fix Hospital Statuses'),
        ),
      ),
    );
  }
}
