import 'package:flutter/material.dart';
import 'package:health_connect/patient/doctor_search_results_page.dart';

class AllSpecialtiesPage extends StatefulWidget {
  final String patientId;

  const AllSpecialtiesPage({super.key, required this.patientId});

  static final List<Map<String, dynamic>> allSpecialties = [
    {'name': 'General', 'icon': Icons.medical_services, 'color': const Color(0xFF2196F3)},
    {'name': 'Emergency Medicine', 'icon': Icons.local_hospital, 'color': const Color(0xFFE53935)},
    {'name': 'Family Medicine', 'icon': Icons.home, 'color': const Color(0xFF4CAF50)},
    {'name': 'Cardiology', 'icon': Icons.favorite, 'color': const Color(0xFFE53935)},
    {'name': 'Dermatology', 'icon': Icons.opacity, 'color': const Color(0xFFFF9800)},
    {'name': 'Endocrinology', 'icon': Icons.science, 'color': const Color(0xFF9C27B0)},
    {'name': 'Gastroenterology', 'icon': Icons.water_drop, 'color': const Color(0xFF795548)},
    {'name': 'Hematology', 'icon': Icons.bloodtype, 'color': const Color(0xFFD32F2F)},
    {'name': 'Infectious Diseases', 'icon': Icons.coronavirus, 'color': const Color(0xFF673AB7)},
    {'name': 'Nephrology', 'icon': Icons.healing, 'color': const Color(0xFF2196F3)},
    {'name': 'Oncology', 'icon': Icons.cell_tower, 'color': const Color(0xFF9C27B0)},
    {'name': 'Rheumatology', 'icon': Icons.accessibility_new, 'color': const Color(0xFF00BCD4)},
    {'name': 'General Surgery', 'icon': Icons.content_cut, 'color': const Color(0xFF607D8B)},
    {'name': 'Orthopedic Surgery', 'icon': Icons.accessibility, 'color': const Color(0xFF00BCD4)},
    {'name': 'Neurosurgery', 'icon': Icons.psychology, 'color': const Color(0xFF3F51B5)},
    {'name': 'Plastic Surgery', 'icon': Icons.face, 'color': const Color(0xFFE91E63)},
    {'name': 'Urology', 'icon': Icons.outlined_flag, 'color': const Color(0xFF2196F3)},
    {'name': 'Obstetrics & Gynecology', 'icon': Icons.pregnant_woman, 'color': const Color(0xFFE91E63)},
    {'name': 'Pediatrics', 'icon': Icons.child_care, 'color': const Color(0xFF9C27B0)},
    {'name': 'Neonatology', 'icon': Icons.crib, 'color': const Color(0xFFFFC107)},
    {'name': 'Radiology', 'icon': Icons.biotech, 'color': const Color(0xFF0D719C)},
    {'name': 'Pathology', 'icon': Icons.miscellaneous_services, 'color': const Color(0xFF795548)},
    {'name': 'Laboratory Medicine', 'icon': Icons.science, 'color': const Color(0xFF4CAF50)},
    {'name': 'Psychiatry', 'icon': Icons.menu_book, 'color': const Color(0xFF673AB7)},
    {'name': 'Psychology', 'icon': Icons.self_improvement, 'color': const Color(0xFF00BCD4)},
    {'name': 'Ophthalmology', 'icon': Icons.visibility, 'color': const Color(0xFF0D9C78)},
    {'name': 'ENT (Ear, Nose, Throat)', 'icon': Icons.record_voice_over, 'color': const Color(0xFF2196F3)},
    {'name': 'Audiology', 'icon': Icons.hearing, 'color': const Color(0xFF9C27B0)},
    {'name': 'Dental', 'icon': Icons.water_drop_outlined, 'color': const Color(0xFF2196F3)},
    {'name': 'Physiotherapy', 'icon': Icons.fitness_center, 'color': const Color(0xFF4CAF50)},
    {'name': 'Nutrition & Dietetics', 'icon': Icons.restaurant, 'color': const Color(0xFF8BC34A)},
    {'name': 'Pulmonology', 'icon': Icons.air, 'color': const Color(0xFF03A9F4)},
    {'name': 'Allergy & Immunology', 'icon': Icons.shield, 'color': const Color(0xFF9C27B0)},
    {'name': 'Geriatrics', 'icon': Icons.elderly, 'color': const Color(0xFF795548)},
    {'name': 'Palliative Care', 'icon': Icons.spa, 'color': const Color(0xFF4CAF50)},
  ];

  @override
  State<AllSpecialtiesPage> createState() => _AllSpecialtiesPageState();
}

class _AllSpecialtiesPageState extends State<AllSpecialtiesPage> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _filteredSpecialties = [];

  @override
  void initState() {
    super.initState();
    _filteredSpecialties = AllSpecialtiesPage.allSpecialties;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterSpecialties(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredSpecialties = AllSpecialtiesPage.allSpecialties;
      } else {
        _filteredSpecialties = AllSpecialtiesPage.allSpecialties.where((specialty) {
          final name = specialty['name'] as String;
          return name.toLowerCase().contains(query.toLowerCase());
        }).toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'All Specialties',
          style: TextStyle(color: Color(0xFF1E293B), fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Choose a specialty to find doctors',
                  style: TextStyle(fontSize: 14, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _searchController,
                  onChanged: _filterSpecialties,
                  decoration: InputDecoration(
                    hintText: 'Search specialties...',
                    hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
                    prefixIcon: const Icon(Icons.search, color: Color(0xFF2563EB)),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade200),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade200),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _filteredSpecialties.isEmpty
                ? _buildEmptyState()
                : GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      // FIX: Using mainAxisExtent ensures the card never overflows vertically
                      mainAxisExtent: 110, 
                    ),
                    itemCount: _filteredSpecialties.length,
                    itemBuilder: (context, index) {
                      return _buildSpecialtyCard(context, _filteredSpecialties[index]);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off_rounded, size: 80, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          const Text('No specialties found', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
          const Text('Try a different keyword', style: TextStyle(color: Color(0xFF94A3B8))),
        ],
      ),
    );
  }

  Widget _buildSpecialtyCard(BuildContext context, Map<String, dynamic> specialty) {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DoctorSearchResultsPage(
              patientId: widget.patientId,
              selectedSpecialty: specialty['name'] as String,
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(15),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 55,
            width: 55,
            decoration: BoxDecoration(
              color: (specialty['color'] as Color).withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: (specialty['color'] as Color).withOpacity(0.1)),
            ),
            child: Icon(
              specialty['icon'] as IconData,
              color: specialty['color'] as Color,
              size: 26,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            specialty['name'] as String,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1E293B),
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}