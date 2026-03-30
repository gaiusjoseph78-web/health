import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class HospitalScanManagementPage extends StatefulWidget {
  final String hospitalId;

  const HospitalScanManagementPage({super.key, required this.hospitalId});

  @override
  State<HospitalScanManagementPage> createState() =>
      _HospitalScanManagementPageState();
}

class _HospitalScanManagementPageState
    extends State<HospitalScanManagementPage> {
  final List<Map<String, dynamic>> allScans = [
    {'name': 'X-Ray', 'icon': Icons.image, 'color': Color(0xFF2196F3)},
    {'name': 'CT Scan', 'icon': Icons.blur_on, 'color': Color(0xFF9C27B0)},
    {
      'name': 'MRI Scan',
      'icon': Icons.center_focus_strong,
      'color': Color(0xFF0D9C29),
    },
    {'name': 'Ultrasound', 'icon': Icons.waves, 'color': Color(0xFFFF9800)},
    {
      'name': 'Mammography',
      'icon': Icons.water_drop,
      'color': Color(0xFFE91E63),
    },
    {
      'name': 'Bone Density',
      'icon': Icons.accessibility_new,
      'color': Color(0xFF00BCD4),
    },
    {
      'name': 'PET Scan',
      'icon': Icons.brightness_high,
      'color': Color(0xFF3F51B5),
    },
    {'name': 'Fluoroscopy', 'icon': Icons.videocam, 'color': Color(0xFF795548)},
  ];

  Set<String> enabledScans = {};
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadEnabledScans();
  }

  Future<void> _loadEnabledScans() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('accounts')
          .doc(widget.hospitalId)
          .get();

      if (doc.exists && mounted) {
        final data = doc.data() as Map<String, dynamic>;
        final scans = List<String>.from(data['availableScans'] ?? []);
        setState(() {
          enabledScans = scans.toSet();
          isLoading = false;
        });
      } else {
        setState(() {
          isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading scans: $e');
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> _toggleScan(String scanName) async {
    setState(() {
      if (enabledScans.contains(scanName)) {
        enabledScans.remove(scanName);
      } else {
        enabledScans.add(scanName);
      }
    });

    try {
      await FirebaseFirestore.instance
          .collection('accounts')
          .doc(widget.hospitalId)
          .update({
            'availableScans': enabledScans.toList(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
    } catch (e) {
      print('Error updating scans: $e');
      // Revert on error
      setState(() {
        if (enabledScans.contains(scanName)) {
          enabledScans.remove(scanName);
        } else {
          enabledScans.add(scanName);
        }
      });
    }
  }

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
          'Available Scans',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        centerTitle: true,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Info Banner
                Container(
                  margin: const EdgeInsets.all(20),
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
                          Icons.medical_information_outlined,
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
                              'Scan Services',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0D719C),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${enabledScans.length} of ${allScans.length} scans enabled',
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
                ),

                // Scan List
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: allScans.length,
                    itemBuilder: (context, index) {
                      final scan = allScans[index];
                      final isEnabled = enabledScans.contains(scan['name']);

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(16),
                          leading: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: (scan['color'] as Color).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              scan['icon'] as IconData,
                              color: scan['color'] as Color,
                              size: 24,
                            ),
                          ),
                          title: Text(
                            scan['name'] as String,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              isEnabled
                                  ? 'Available for booking'
                                  : 'Currently disabled',
                              style: TextStyle(
                                fontSize: 12,
                                color: isEnabled
                                    ? Colors.green
                                    : Colors.grey.shade600,
                              ),
                            ),
                          ),
                          trailing: Switch(
                            value: isEnabled,
                            onChanged: (value) =>
                                _toggleScan(scan['name'] as String),
                            activeThumbColor: Colors.green,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
