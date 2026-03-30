import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class PatientMedicalHistoryPage extends StatefulWidget {
  final String patientId;
  const PatientMedicalHistoryPage({super.key, required this.patientId});

  @override
  State<PatientMedicalHistoryPage> createState() =>
      _PatientMedicalHistoryPageState();
}

class _PatientMedicalHistoryPageState extends State<PatientMedicalHistoryPage> {
  // Theme constants
  static const Color accentBlue = Color(0xFF2563EB);
  static const Color slate800 = Color(0xFF1E293B);
  static const Color slate500 = Color(0xFF64748B);
  static const Color bgColor = Color(0xFFF8FAFC);

  // State Management
  String selectedCategory = "All";
  final List<String> categories = ["All", "Diagnosis", "Treatments", "Reports"];
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('treatments')
            .where('patientId', isEqualTo: widget.patientId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(strokeWidth: 2),
            );
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return _buildEmptyState();
          }

          // Combined Filtering Logic: Category + Search Keyword
          final allDocs = snapshot.data!.docs;
          final filteredDocs = allDocs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final diagnosis = (data['diagnosis'] ?? "")
                .toString()
                .toLowerCase();
            final treatment = (data['treatmentPlan'] ?? "")
                .toString()
                .toLowerCase();
            final query = _searchQuery.toLowerCase();

            // 1. Check Search Query
            bool matchesSearch =
                diagnosis.contains(query) || treatment.contains(query);

            // 2. Check Category
            bool matchesCategory = true;
            if (selectedCategory == "Diagnosis") {
              matchesCategory = data['diagnosis'] != null;
            }
            if (selectedCategory == "Treatments") {
              matchesCategory = data['treatmentPlan'] != null;
            }
            if (selectedCategory == "Reports") {
              matchesCategory = data['reportImageBase64'] != null;
            }

            return matchesSearch && matchesCategory;
          }).toList();

          final Map<String, List<Map<String, dynamic>>> grouped = {};
          DateTime? lastVisit;

          for (var doc in filteredDocs) {
            final data = doc.data() as Map<String, dynamic>;
            final hospId = data['hospitalId'] ?? "Unknown Hospital";
            grouped.putIfAbsent(hospId, () => []);
            grouped[hospId]!.add(data);

            final date = (data['createdAt'] as Timestamp).toDate();
            if (lastVisit == null || date.isAfter(lastVisit)) lastVisit = date;
          }

          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // 1. App Bar
              SliverAppBar(
                expandedHeight: 90,
                pinned: true,
                elevation: 0,
                backgroundColor: Colors.white,
                flexibleSpace: const FlexibleSpaceBar(
                  centerTitle: false,
                  titlePadding: EdgeInsets.only(left: 20, bottom: 16),
                  title: Text(
                    "Medical Records",
                    style: TextStyle(
                      color: slate800,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),

              // 2. Search Bar
              SliverToBoxAdapter(child: _buildSearchBar()),

              // 3. Tab selection bar
              SliverToBoxAdapter(child: _buildFilterBar()),

              // 4. Metrics
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: _buildMetricsRow(
                    grouped.length,
                    filteredDocs.length,
                    lastVisit,
                  ),
                ),
              ),

              // 5. List Content
              filteredDocs.isEmpty
                  ? SliverToBoxAdapter(child: _buildNoResultsState())
                  : SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final entry = grouped.entries.toList()[index];
                        return _buildHospitalGroup(entry.key, entry.value);
                      }, childCount: grouped.length),
                    ),
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
          );
        },
      ),
    );
  }

  // --- SEARCH BAR UI ---
  Widget _buildSearchBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: TextField(
        controller: _searchController,
        onChanged: (value) => setState(() => _searchQuery = value),
        decoration: InputDecoration(
          hintText: "Search diagnosis or medicine...",
          prefixIcon: const Icon(Icons.search, color: slate500, size: 20),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = "");
                  },
                )
              : null,
          filled: true,
          fillColor: bgColor,
          contentPadding: const EdgeInsets.symmetric(vertical: 0),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  // --- TAB BAR UI ---
  Widget _buildFilterBar() {
    return Container(
      height: 60,
      color: Colors.white,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final isSelected = selectedCategory == categories[index];
          return GestureDetector(
            onTap: () => setState(() => selectedCategory = categories[index]),
            child: Container(
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 24),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected ? accentBlue.withOpacity(0.1) : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isSelected ? accentBlue : Colors.grey.shade300,
                  width: 1.5,
                ),
              ),
              child: Text(
                categories[index],
                style: TextStyle(
                  color: isSelected ? accentBlue : slate500,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // --- METRICS & CONTENT UI ---

  Widget _buildMetricsRow(
    int hospitalCount,
    int totalRecords,
    DateTime? lastVisit,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          _metricCard(
            "Results",
            totalRecords.toString(),
            Icons.layers_outlined,
            accentBlue,
          ),
          _metricCard(
            "Hospitals",
            hospitalCount.toString(),
            Icons.domain,
            Colors.teal,
          ),
          if (lastVisit != null)
            _metricCard(
              "Latest",
              DateFormat('MMM d').format(lastVisit),
              Icons.event_note,
              Colors.orange,
            ),
        ],
      ),
    );
  }

  Widget _metricCard(String label, String value, IconData icon, Color color) {
    return Container(
      width: 125,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: slate800,
            ),
          ),
          Text(label, style: const TextStyle(fontSize: 11, color: slate500)),
        ],
      ),
    );
  }

  Widget _buildHospitalGroup(
    String hospitalId,
    List<Map<String, dynamic>> records,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            hospitalId.toUpperCase(),
            style: const TextStyle(
              color: slate500,
              fontWeight: FontWeight.w800,
              fontSize: 11,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 15),
          ...records.map((r) => _buildRecordTimelineItem(r)),
        ],
      ),
    );
  }

  Widget _buildRecordTimelineItem(Map<String, dynamic> record) {
    final date = (record['createdAt'] as Timestamp).toDate();
    return Container(
      margin: const EdgeInsets.only(left: 7),
      decoration: const BoxDecoration(
        border: Border(left: BorderSide(color: Color(0xFFE2E8F0), width: 2)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: 20, bottom: 20),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFF1F5F9)),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  DateFormat('MMM dd, yyyy').format(date),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: accentBlue,
                    fontSize: 12,
                  ),
                ),
              ),
              if (record['diagnosis'] != null)
                _buildDetailSection(
                  "DIAGNOSIS",
                  record['diagnosis'],
                  Colors.blue,
                ),
              if (record['treatmentPlan'] != null)
                _buildDetailSection(
                  "TREATMENT",
                  record['treatmentPlan'],
                  Colors.green,
                ),
              if (record['reportImageBase64'] != null)
                _buildReportImage(record['reportImageBase64']),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailSection(String label, String content, Color accent) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: accent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            content,
            style: const TextStyle(fontSize: 13, color: slate800, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildReportImage(String base64) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(
          base64Decode(base64),
          height: 150,
          width: double.infinity,
          fit: BoxFit.cover,
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(child: Text("No records found."));
  }

  Widget _buildNoResultsState() {
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.search_off_rounded, size: 50, color: Colors.grey[300]),
            const SizedBox(height: 10),
            Text(
              "No results for '$_searchQuery'",
              style: const TextStyle(color: slate500),
            ),
          ],
        ),
      ),
    );
  }
}
