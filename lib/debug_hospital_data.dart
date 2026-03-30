import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class DebugHospitalDataPage extends StatelessWidget {
  const DebugHospitalDataPage({super.key});

  Future<void> _debugHospitalData() async {
    print('🔍 DEBUG: Checking all accounts in database...');

    try {
      // Get ALL accounts first
      final allAccounts = await FirebaseFirestore.instance
          .collection('accounts')
          .get();

      print('📊 Total accounts found: ${allAccounts.docs.length}');

      for (var doc in allAccounts.docs) {
        final data = doc.data();
        print('''
🏥 Account: ${doc.id}
   Role: ${data['role']}
   Name: ${data['hospitalName'] ?? data['name'] ?? 'No name'}
   Status: ${data['status']}
   Available Scans: ${data['availableScans']}
   Type of availableScans: ${data['availableScans']?.runtimeType}
   Email: ${data['email']}
   ---
        ''');
      }

      // Now check hospitals specifically
      print('🏥 Checking hospitals only...');
      final hospitals = await FirebaseFirestore.instance
          .collection('accounts')
          .where('role', isEqualTo: 'hospital')
          .get();

      print('🏥 Hospitals found: ${hospitals.docs.length}');

      for (var doc in hospitals.docs) {
        final data = doc.data();
        print('''
🏥 Hospital: ${doc.id}
   Name: ${data['hospitalName'] ?? data['name']}
   Status: ${data['status']}
   Available Scans: ${data['availableScans']}
   ---
        ''');
      }
    } catch (e) {
      print('❌ Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Debug Hospital Data')),
      body: Center(
        child: ElevatedButton(
          onPressed: _debugHospitalData,
          child: const Text('Check Hospital Data'),
        ),
      ),
    );
  }
}
