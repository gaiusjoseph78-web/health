import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'custom_snackbar_util.dart';

class MedicalRecordsPage extends StatefulWidget {
  final String patientId;
  const MedicalRecordsPage({super.key, required this.patientId});

  @override
  State<MedicalRecordsPage> createState() => _MedicalRecordsPageState();
}

class _MedicalRecordsPageState extends State<MedicalRecordsPage> {
  // Theme constants
  static const Color accentBlue = Color(0xFF2196F3);
  static const Color slate800 = Color(0xFF1E293B);
  static const Color slate500 = Color(0xFF64748B);
  static const Color bgColor = Color(0xFFF8FAFC);

  // State
  bool isLoading = true;
  String selectedTab = "Visits";
  final List<String> tabs = ["Visits", "Diagnosis & Treatment Plans", "Scan Reports", "Cancelled"];
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";

  // Data
  List<Map<String, dynamic>> allRecords = [];

  @override
  void initState() {
    super.initState();
    _loadAllRecords();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAllRecords() async {
    setState(() => isLoading = true);
    
    try {
      // Fetch treatments
      final treatmentsSnapshot = await FirebaseFirestore.instance
          .collection('treatments')
          .where('patientId', isEqualTo: widget.patientId)
          .orderBy('createdAt', descending: true)
          .get();

      // Fetch appointments
      final appointmentsSnapshot = await FirebaseFirestore.instance
          .collection('appointments')
          .where('patientId', isEqualTo: widget.patientId)
          .orderBy('createdAt', descending: true)
          .get();

      // Fetch radiology scans
      final radiologySnapshot = await FirebaseFirestore.instance
          .collection('radiology_appointments')
          .where('patientId', isEqualTo: widget.patientId)
          .orderBy('createdAt', descending: true)
          .get();

      List<Map<String, dynamic>> combined = [];

      // Process treatments
      for (var doc in treatmentsSnapshot.docs) {
        final data = doc.data();
        // Skip if createdAt is null
        if (data['createdAt'] == null) continue;
        
        combined.add({
          ...data,
          'id': doc.id,
          'category': 'Diagnosis',
          'date': (data['createdAt'] as Timestamp).toDate(),
          'title': data['diagnosis'] ?? data['treatmentPlan'] ?? 'Medical Record',
          'subtitle': data['hospitalName'] ?? data['doctorName'] ?? 'Hospital',
          'source': 'treatment',
        });
      }

      // Process appointments
      for (var doc in appointmentsSnapshot.docs) {
        final data = doc.data();
        // Use date field if available, otherwise use createdAt
        Timestamp? timestamp;
        if (data['date'] != null) {
          timestamp = data['date'] as Timestamp;
        } else if (data['createdAt'] != null) {
          timestamp = data['createdAt'] as Timestamp;
        } else {
          // Skip if no valid timestamp
          continue;
        }
        
        // Determine category based on status
        String category = 'Visits';
        if (data['status']?.toString().toLowerCase() == 'cancelled') {
          category = 'cancelled';
        }
        
        combined.add({
          ...data,
          'id': doc.id,
          'category': category,
          'date': timestamp.toDate(),
          'title': '${data['specialization'] ?? 'Appointment'} Consultation',
          'subtitle': data['hospitalName'] ?? 'Hospital',
          'source': 'appointment',
        });
      }

      // Process radiology scans
      for (var doc in radiologySnapshot.docs) {
        final data = doc.data();
        // Skip if createdAt is null
        if (data['createdAt'] == null) continue;
        
        // Only include completed or confirmed scans in Scan Reports tab
        final status = data['status']?.toString().toLowerCase();
        if (status == 'pending' || status == 'cancelled') continue;
        
        combined.add({
          ...data,
          'id': doc.id,
          'category': 'Scan Reports',
          'date': (data['createdAt'] as Timestamp).toDate(),
          'title': '${data['scanType']} - ${data['bodyPart']}',
          'subtitle': data['hospitalName'] ?? 'Radiology Center',
          'source': 'radiology',
          'scanType': data['scanType'],
          'bodyPart': data['bodyPart'],
          'reportStatus': data['status'] ?? 'completed',
        });
      }

      // Sort by date (newest first)
      combined.sort((a, b) => b['date'].compareTo(a['date']));

      setState(() {
        allRecords = combined;
        isLoading = false;
      });
    } catch (e) {
      print('Error loading medical records: $e');
      setState(() {
        isLoading = false;
      });
      if (mounted) {
        CustomSnackBarUtil.error(
          context: context,
          message: 'Error loading records: ${e.toString()}',
          duration: const Duration(seconds: 4),
        );
      }
    }
  }

  // --- PDF GENERATION FOR A SINGLE SELECTED RECORD ---
  Future<void> _generateSinglePdf(Map<String, dynamic> record) async {
    final pdf = pw.Document();
  
    // Load Logo
    final netImage = await imageFromAssetBundle('assets/icons/app_icon.png');
  
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Padding(
            padding: const pw.EdgeInsets.all(30),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Professional Header with Hospital Branding
                pw.Container(
                  padding: const pw.EdgeInsets.all(15),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.blue50,
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            "HEALTH CONNECT",
                            style: pw.TextStyle(
                              fontSize: 20,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.blue900,
                            ),
                          ),
                          pw.Text(
                            "Professional Medical Consultation Report",
                            style: pw.TextStyle(
                              fontSize: 12,
                              color: PdfColors.blue700,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.Text(
                            "Comprehensive Healthcare Solutions",
                            style: pw.TextStyle(
                              fontSize: 10,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ],
                      ),
                      pw.Container(
                        height: 50,
                        width: 50,
                        child: pw.Image(netImage),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 20),
  
                // Report Information
                pw.Container(
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.blue200),
                    borderRadius: pw.BorderRadius.circular(5),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        "REPORT DETAILS",
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.blue800,
                        ),
                      ),
                      pw.SizedBox(height: 8),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            "Report ID: ${record['id']}",
                            style: pw.TextStyle(fontSize: 10),
                          ),
                          pw.Text(
                            "Date: ${DateFormat('dd MMM yyyy').format(record['date'])}",
                            style: pw.TextStyle(fontSize: 10),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        "Patient ID: ${widget.patientId}",
                        style: pw.TextStyle(fontSize: 10),
                      ),
                      pw.SizedBox(height: 4),
                      if (record['hospitalName'] != null)
                        pw.Text(
                          "Hospital: ${record['hospitalName']}",
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      if (record['doctorName'] != null)
                        pw.Text(
                          "Doctor: Dr. ${record['doctorName']}",
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      if (record['specialization'] != null)
                        pw.Text(
                          "Specialization: ${record['specialization']}",
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 25),
  
                // Medical Information Sections
                pw.Container(
                  padding: const pw.EdgeInsets.all(15),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey50,
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      // Title Section
                      pw.Container(
                        padding: const pw.EdgeInsets.all(10),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.white,
                          borderRadius: pw.BorderRadius.circular(5),
                          border: pw.Border.all(color: PdfColors.blue300),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              "CONSULTATION TITLE",
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.blue800,
                              ),
                            ),
                            pw.SizedBox(height: 5),
                            pw.Text(
                              record['title'],
                              style: pw.TextStyle(
                                fontSize: 16,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.black,
                              ),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Text(
                              record['subtitle'],
                              style: pw.TextStyle(
                                fontSize: 12,
                                color: PdfColors.grey700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      pw.SizedBox(height: 20),
  
                      // Symptoms Section (if available)
                      if (record['symptoms'] != null && 
                          record['symptoms'].toString().isNotEmpty) ...[
                        pw.Container(
                          padding: const pw.EdgeInsets.all(10),
                          decoration: pw.BoxDecoration(
                            color: PdfColors.white,
                            borderRadius: pw.BorderRadius.circular(5),
                            border: pw.Border.all(color: PdfColors.red300),
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                "SYMPTOMS",
                                style: pw.TextStyle(
                                  fontSize: 11,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColors.red800,
                                ),
                              ),
                              pw.SizedBox(height: 8),
                              pw.Text(
                                record['symptoms'],
                                style: pw.TextStyle(
                                  fontSize: 11,
                                  color: PdfColors.black,
                                  lineSpacing: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        pw.SizedBox(height: 15),
                      ],
  
                      // Diagnosis Section
                      if (record['diagnosis'] != null && 
                          record['diagnosis'].toString().isNotEmpty) ...[
                        pw.Container(
                          padding: const pw.EdgeInsets.all(10),
                          decoration: pw.BoxDecoration(
                            color: PdfColors.white,
                            borderRadius: pw.BorderRadius.circular(5),
                            border: pw.Border.all(color: PdfColors.orange300),
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                "DIAGNOSIS & FINDINGS",
                                style: pw.TextStyle(
                                  fontSize: 11,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColors.orange800,
                                ),
                              ),
                              pw.SizedBox(height: 8),
                              pw.Text(
                                record['diagnosis'],
                                style: pw.TextStyle(
                                  fontSize: 11,
                                  color: PdfColors.black,
                                  lineSpacing: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        pw.SizedBox(height: 15),
                      ],
  
                      // Treatment Plan Section
                      if (record['treatmentPlan'] != null && 
                          record['treatmentPlan'].toString().isNotEmpty) ...[
                        pw.Container(
                          padding: const pw.EdgeInsets.all(10),
                          decoration: pw.BoxDecoration(
                            color: PdfColors.white,
                            borderRadius: pw.BorderRadius.circular(5),
                            border: pw.Border.all(color: PdfColors.green300),
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                "TREATMENT PLAN & RECOMMENDATIONS",
                                style: pw.TextStyle(
                                  fontSize: 11,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColors.green800,
                                ),
                              ),
                              pw.SizedBox(height: 8),
                              pw.Text(
                                record['treatmentPlan'],
                                style: pw.TextStyle(
                                  fontSize: 11,
                                  color: PdfColors.black,
                                  lineSpacing: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        pw.SizedBox(height: 15),
                      ],
  
                      // Notes Section (if available)
                      if (record['notes'] != null && 
                          record['notes'].toString().isNotEmpty) ...[
                        pw.Container(
                          padding: const pw.EdgeInsets.all(10),
                          decoration: pw.BoxDecoration(
                            color: PdfColors.white,
                            borderRadius: pw.BorderRadius.circular(5),
                            border: pw.Border.all(color: PdfColors.purple300),
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                "ADDITIONAL NOTES",
                                style: pw.TextStyle(
                                  fontSize: 11,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColors.purple800,
                                ),
                              ),
                              pw.SizedBox(height: 8),
                              pw.Text(
                                record['notes'],
                                style: pw.TextStyle(
                                  fontSize: 11,
                                  color: PdfColors.black,
                                  lineSpacing: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        pw.SizedBox(height: 15),
                      ],
  
                      // Medications Section (if available)
                      if (record['medications'] != null && 
                          record['medications'].toString().isNotEmpty) ...[
                        pw.Container(
                          padding: const pw.EdgeInsets.all(10),
                          decoration: pw.BoxDecoration(
                            color: PdfColors.white,
                            borderRadius: pw.BorderRadius.circular(5),
                            border: pw.Border.all(color: PdfColors.teal300),
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                "MEDICATIONS PRESCRIBED",
                                style: pw.TextStyle(
                                  fontSize: 11,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColors.teal800,
                                ),
                              ),
                              pw.SizedBox(height: 8),
                              pw.Text(
                                record['medications'],
                                style: pw.TextStyle(
                                  fontSize: 11,
                                  color: PdfColors.black,
                                  lineSpacing: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Cancellation Information (if cancelled)
                      if (record['status']?.toString().toLowerCase() == 'cancelled') ...[
                        pw.Container(
                          padding: const pw.EdgeInsets.all(10),
                          decoration: pw.BoxDecoration(
                            color: PdfColors.white,
                            borderRadius: pw.BorderRadius.circular(5),
                            border: pw.Border.all(color: PdfColors.red300),
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                "CANCELLATION INFORMATION",
                                style: pw.TextStyle(
                                  fontSize: 11,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColors.red800,
                                ),
                              ),
                              pw.SizedBox(height: 8),
                              if (record['cancellationReason'] != null)
                                pw.Text(
                                  "Reason: ${record['cancellationReason']}",
                                  style: pw.TextStyle(
                                    fontSize: 11,
                                    color: PdfColors.black,
                                    lineSpacing: 1.5,
                                  ),
                                ),
                              if (record['cancelledAt'] != null)
                                pw.SizedBox(height: 4),
                              if (record['cancelledAt'] != null)
                                pw.Text(
                                  "Cancelled on: ${DateFormat('dd MMM yyyy, hh:mm a').format((record['cancelledAt'] as Timestamp).toDate())}",
                                  style: pw.TextStyle(
                                    fontSize: 10,
                                    color: PdfColors.grey700,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
  
                pw.Spacer(),
  
                // Professional Footer
                pw.Container(
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.blue900,
                    borderRadius: pw.BorderRadius.circular(5),
                  ),
                  child: pw.Column(
                    children: [
                      pw.Text(
                        "Health Connect",
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        "This is a verified digital medical record. For any questions, contact your healthcare provider.",
                        style: pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.white,
                        ),
                        textAlign: pw.TextAlign.center,
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        "Generated on ${DateFormat('dd MMM yyyy HH:mm').format(DateTime.now())}",
                        style: pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.grey300,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  
    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
      name: 'Medical_Report_${record['id']}',
    );
  }

  @override
  Widget build(BuildContext context) {
    // Filter logic
    final filtered = allRecords.where((r) {
      bool matchesTab;
      if (selectedTab == "Cancelled") {
        // Show only cancelled appointments
        matchesTab = r['category'] == 'Cancelled' || r['status']?.toString().toLowerCase() == 'cancelled';
      } else if (selectedTab == "Diagnosis & Treatment Plans") {
        // Show both diagnosis and treatment plans
        matchesTab = r['category'] == "Diagnosis" || r['category'] == "Treatment Plans";
      } else if (selectedTab == "Scan Reports") {
        // Show only radiology scan reports
        matchesTab = r['category'] == "Scan Reports";
      } else {
        // For Visits tab, exclude cancelled appointments and scan reports
        matchesTab = r['category'] == selectedTab && 
                    r['status']?.toString().toLowerCase() != 'cancelled' &&
                    r['category'] != 'Scan Reports';
      }
      
      bool matchesSearch =
          r['title'].toString().toLowerCase().contains(
            _searchQuery.toLowerCase(),
          ) ||
          r['subtitle'].toString().toLowerCase().contains(
            _searchQuery.toLowerCase(),
          );
      return matchesTab && matchesSearch;
    }).toList();

    return Scaffold(
      backgroundColor: bgColor,
      // Removed the global floating button
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildSearchBar(),
            _buildTabSelector(),
            Expanded(
              child: isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _buildRecordsList(filtered),
            ),
            SizedBox(height: 50),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            "Medical Records",
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: slate800,
            ),
          ),
          IconButton(
            onPressed: _loadAllRecords,
            icon: const Icon(Icons.refresh, color: accentBlue),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: TextField(
        controller: _searchController,
        onChanged: (v) => setState(() => _searchQuery = v),
        decoration: InputDecoration(
          hintText: "Search records...",
          prefixIcon: const Icon(Icons.search, color: slate500),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: BorderSide.none,
          ),
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }

  Widget _buildTabSelector() {
    return SizedBox(
      height: 60,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 15),
        itemCount: tabs.length,
        itemBuilder: (context, index) {
          final isSelected = selectedTab == tabs[index];
          return GestureDetector(
            onTap: () => setState(() => selectedTab = tabs[index]),
            child: Container(
              margin: const EdgeInsets.only(right: 10, top: 10, bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 25),
              decoration: BoxDecoration(
                color: isSelected ? accentBlue.withOpacity(0.1) : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? accentBlue : Colors.grey.shade300,
                  width: 1.5,
                ),
              ),
              child: Center(
                child: Text(
                  tabs[index],
                  style: TextStyle(
                    color: isSelected ? accentBlue : slate500,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildRecordsList(List<Map<String, dynamic>> records) {
    if (records.isEmpty) {
      return const Center(child: Text("No records found."));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: records.length,
      itemBuilder: (context, index) {
        final r = records[index];
        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with title and print icon
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        r['title'],
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: slate800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.print_outlined, color: accentBlue),
                      onPressed: () => _generateSinglePdf(r),
                      tooltip: "Print this report",
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                
                // Date
                Row(
                  children: [
                    Icon(Icons.calendar_today, size: 14, color: slate500),
                    const SizedBox(width: 4),
                    Text(
                      DateFormat('MMM dd, yyyy').format(r['date']),
                      style: const TextStyle(fontSize: 12, color: slate500),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                
                // Status badge for cancelled appointments
                if (r['status']?.toString().toLowerCase() == 'cancelled') ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.cancel, size: 16, color: Colors.red),
                        const SizedBox(width: 6),
                        const Text(
                          'CANCELLED',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                
                // Pill-shaped filters for Hospital and Doctor
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    // Hospital pill
                    if (r['hospitalName'] != null && r['hospitalName'].toString().isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: accentBlue.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: accentBlue.withOpacity(0.3)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.business, size: 14, color: accentBlue),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                r['hospitalName'],
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: accentBlue,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    
                    // Doctor pill
                    if (r['doctorName'] != null && r['doctorName'].toString().isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.orange.withOpacity(0.3)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.person, size: 14, color: Colors.orange),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Dr. ${r['doctorName']}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.orange,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    
                    // Specialization pill
                    if (r['specialization'] != null && r['specialization'].toString().isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.purple.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.purple.withOpacity(0.3)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.medical_services, size: 14, color: Colors.purple),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                r['specialization'],
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.purple,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                
                // Cancellation reason for cancelled appointments
                if (r['status']?.toString().toLowerCase() == 'cancelled' && 
                    r['cancellationReason'] != null && 
                    r['cancellationReason'].toString().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.info_outline, size: 16, color: Colors.red),
                            const SizedBox(width: 6),
                            const Text(
                              'Cancellation Reason',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.red,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          r['cancellationReason'],
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF1E293B),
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
      },
    );
  }

  IconData _getIcon(String category) => Icons.description;
}
