import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:health_connect/patient/book_appointment_page.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:geolocator/geolocator.dart'; // GPS for distance calculation

class DoctorSearchResultsPage extends StatefulWidget {
  final String patientId;
  final String? searchQuery;
  final String? selectedSpecialty;

  const DoctorSearchResultsPage({
    super.key,
    required this.patientId,
    this.searchQuery,
    this.selectedSpecialty,
  });

  @override
  State<DoctorSearchResultsPage> createState() => _DoctorSearchResultsPageState();
}

class _DoctorSearchResultsPageState extends State<DoctorSearchResultsPage> {
  final searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode(); // Focus tracker for search bar
  Position? userPosition; // Store user GPS coordinates
  List<Map<String, dynamic>> allDoctors = [];
  List<Map<String, dynamic>> filteredDoctors = [];
  bool isLoading = true;
  bool isAiAnalyzing = false; // New state for AI loading
  String currentSearchQuery = '';
  String? aiSuggestedSpecialty; // Store AI's suggestion
  Timer? _debounce; // Debounce timer for search
  bool isEmergency = false; // Emergency flag for life-threatening symptoms

  // Keyword to Specialty Mapper (Fail-safe mechanism)
  final Map<String, String> _keywordToSpecialty = {
    'heart': 'Cardiology',
    'chest': 'Cardiology',
    'breath': 'Cardiology',
    'skin': 'Dermatology',
    'rash': 'Dermatology',
    'itch': 'Dermatology',
    'baby': 'Pediatrics',
    'child': 'Pediatrics',
    'kid': 'Pediatrics',
    'bone': 'Orthopedics',
    'fracture': 'Orthopedics',
    'joint': 'Orthopedics',
    'brain': 'Neurology',
    'headache': 'Neurology',
    'seizure': 'Neurology',
    'eye': 'Eye Care',
    'vision': 'Eye Care',
    'tooth': 'Dental',
    'gum': 'Dental',
    'mouth': 'Dental',
  };

  // Initialize Gemini Model
  final model = GenerativeModel(
    model: 'gemini-1.5-flash',
    apiKey: 'AIzaSyAcIYlbL_J8kzsSXL1-ZPFrpYMIoqOlPaQ', // ✅ Updated API Key
  );

  @override
  void initState() {
    super.initState();
    searchController.text = widget.searchQuery ?? '';
    currentSearchQuery = widget.searchQuery ?? '';
    _initLocationAndDoctors(); // Get location and fetch doctors
    _searchFocusNode.addListener(() => setState(() {}));
    if (currentSearchQuery.isNotEmpty && mounted) {
      _analyzeSymptoms(currentSearchQuery);
    }
  }

  // Initialize GPS location and fetch doctors
  Future<void> _initLocationAndDoctors() async {
    if (!mounted) return;
    setState(() => isLoading = true);
    
    await _getUserLocation(); // Wait for GPS coordinates first
    
    if (!mounted) return; // Check before fetching doctors
    
    await _fetchDoctors();    // Then fetch doctors and calculate distance
    
    if (currentSearchQuery.isNotEmpty && mounted) {
      _analyzeSymptoms(currentSearchQuery);
    }
  }

  // 📍 REVISED: Robust Location Fetching with Service Check
  Future<void> _getUserLocation() async {
    try {
      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        print("❌ Location services are disabled.");
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied || 
            permission == LocationPermission.deniedForever) {
          return;
        }
      }
      
      // Use a timeout to prevent infinite hanging
      userPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 5),
      );
      print("📍 Location Found: ${userPosition?.latitude}, ${userPosition?.longitude}");
    } catch (e) {
      print("❌ Location error: $e");
    }
  }

  @override
  void dispose() {
    _searchFocusNode.dispose(); // Dispose FocusNode
    searchController.dispose();
    _debounce?.cancel(); // Cancel timer on dispose
    super.dispose();
  }

  // AI Symptom Analysis Logic - Enhanced with Medical Context & Emergency Detection
  Future<void> _analyzeSymptoms(String text) async {
    if (text.isEmpty || text.length < 3) {
      setState(() {
        filteredDoctors = allDoctors;
        aiSuggestedSpecialty = null;
        isEmergency = false;
      });
      return;
    }

    final query = text.toLowerCase();
    String? matchedSpecialty;

    // --- STEP 1: INSTANT KEYWORD CHECK (Fail-safe) ---
    for (var entry in _keywordToSpecialty.entries) {
      if (query.contains(entry.key)) {
        matchedSpecialty = entry.value;
        break;
      }
    }

    // If we found a keyword match, update the UI immediately for "snappy" feel
    if (matchedSpecialty != null) {
      setState(() {
        aiSuggestedSpecialty = matchedSpecialty!;
        _filterListBySpecialty(matchedSpecialty);
      });
    }

    // --- STEP 2: AI DEEP ANALYSIS (The "Smart" Layer with Medical Context) ---
    setState(() => isAiAnalyzing = true);

    // 🧠 ENHANCED SYSTEM PROMPT: Giving the AI medical reasoning + emergency detection
    final prompt = """
      You are a professional Medical Triage Assistant for the 'Health Connect' app.
      
      TASK: Analyze the user's symptom: "$text"
      
      LOGIC:
      - Pain in chest, left arm, or palpitations -> Cardiology
      - Rashes, moles, acne, or hair loss -> Dermatology
      - Children's health, infant fever, or growth -> Pediatrics
      - Bone pain, fractures, or back/joint issues -> Orthopedics
      - Seizures, numbness, migraines, or memory loss -> Neurology
      - Vision, blurry eyes, or redness -> Eye Care
      - Tooth decay, gum pain, or braces -> Dental
      - Fever, cough, general checkup, or multiple vague symptoms -> General
      
      EMERGENCY DETECTION:
      Mark as EMERGENCY if symptoms suggest: heart attack, stroke, can't breathe, unconscious, severe bleeding, chest crushing pain, sudden paralysis, difficulty speaking, facial drooping.
      
      RULES:
      1. Return ONLY in this format: Specialty | EmergencyStatus
      2. Example 1: Cardiology | True
      3. Example 2: Dermatology | False
      4. Choose specialty from: Cardiology, Dermatology, Pediatrics, Orthopedics, Neurology, Eye Care, Dental, General
      5. If emergency detected, set EmergencyStatus to True, otherwise False
    """;

    try {
      // Using generateContent with the strong prompt
      final response = await model.generateContent([Content.text(prompt)]);
      
      // Safely handle null response - FIX for TypeError
      final responseText = response.text ?? '';
      final parts = responseText.split('|');
      
      String aiSpec = parts.isNotEmpty ? parts[0].trim().replaceAll(RegExp(r'[^\w\s]'), '') : 'General';
      bool aiEmergency = parts.length > 1 ? parts[1].toLowerCase().contains('true') : false;

      print("🧠 AI Medical Analysis Result: $aiSpec | Emergency: $aiEmergency");

      // Handle edge case where AI writes a sentence despite instructions
      if (aiSpec.contains('Cardiology')) {
        aiSpec = 'Cardiology';
      } else if (aiSpec.contains('Dermatology')) aiSpec = 'Dermatology';
      else if (aiSpec.contains('Pediatrics')) aiSpec = 'Pediatrics';
      else if (aiSpec.contains('Orthopedics')) aiSpec = 'Orthopedics';
      else if (aiSpec.contains('Neurology')) aiSpec = 'Neurology';
      else if (aiSpec.contains('Eye Care')) aiSpec = 'Eye Care';
      else if (aiSpec.contains('Dental')) aiSpec = 'Dental';
      else if (aiSpec.contains('General')) aiSpec = 'General';

      if (mounted) {
        setState(() {
          aiSuggestedSpecialty = aiSpec;
          isEmergency = aiEmergency;
          _filterListBySpecialty(aiSpec);
          isAiAnalyzing = false;
        });
      }
    } catch (e) {
      print("❌ AI API Failed: $e");
      if (mounted) setState(() => isAiAnalyzing = false);
      // If AI fails but Step 1 worked, we are already showing results!
      if (matchedSpecialty == null) _applyFilter();
    }
  }

  // Helper method to filter by specialty (keeps code clean)
  void _filterListBySpecialty(String specialty) {
    final target = specialty.toLowerCase();
    filteredDoctors = allDoctors.where((doc) {
      final docSpec = doc['specialization'].toString().toLowerCase();
      return docSpec.contains(target);
    }).toList();
  }

  Future<void> _fetchDoctors() async {
    if (!mounted) return;
    setState(() => isLoading = true);
    
    try {
      QuerySnapshot snapshot;
      
      if (widget.selectedSpecialty != null) {
        // Filter by specialty
        snapshot = await FirebaseFirestore.instance
            .collection('doctors')
            .where('status', isEqualTo: 'active')
            .where('specialization', isEqualTo: widget.selectedSpecialty)
            .get();
      } else {
        // Get all active doctors
        snapshot = await FirebaseFirestore.instance
            .collection('doctors')
            .where('status', isEqualTo: 'active')
            .get();
      }

      final doctorsList = <Map<String, dynamic>>[];
      
      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        
        // Get hospital details for this doctor
        String hospitalName = 'Not specified';
        String hospitalAddress = '';
        GeoPoint? hospitalLocation;
        
        if (data['hospitalId'] != null) {
          try {
            final hospitalDoc = await FirebaseFirestore.instance
                .collection('accounts')
                .doc(data['hospitalId'])
                .get();
            
            if (hospitalDoc.exists) {
              final hospitalData = hospitalDoc.data() as Map<String, dynamic>;
              hospitalName = hospitalData['hospitalName'] ?? 'Not specified';
              hospitalAddress = hospitalData['address'] ?? '';
              
              // Safely get location field - may not exist in older documents
              if (hospitalData.containsKey('location')) {
                hospitalLocation = hospitalData['location'] as GeoPoint?;
              } else {
                print("⚠️ Hospital '${hospitalData['hospitalName']}' has no location field");
                hospitalLocation = null;
              }
            }
          } catch (e) {
            print("❌ Error fetching hospital ${data['hospitalId']}: $e");
            hospitalLocation = null;
          }
        }
        
        // Calculate distance from user to hospital
        double distance = 0.0;
        String distanceDisplay = 'Distance not available';
        
        if (userPosition != null && hospitalLocation != null) {
          distance = Geolocator.distanceBetween(
            userPosition!.latitude, 
            userPosition!.longitude,
            hospitalLocation.latitude, 
            hospitalLocation.longitude,
          ) / 1000; // Convert to kilometers
          distanceDisplay = '${distance.toStringAsFixed(1)} km';
        } else if (hospitalLocation == null) {
          distanceDisplay = 'Location not set';
        }
        
        doctorsList.add({
          'id': doc.id,
          'name': data['name'] ?? 'Unknown',
          'specialization': data['specialization'] ?? 'General',
          'subSpecialty': data['subSpecialty'] ?? '', 
          'qualification': data['qualification'] ?? '',
          'experience': data['experience'] ?? '0',
          'hospitalId': data['hospitalId'] ?? '',
          'hospitalName': hospitalName,
          'hospitalAddress': hospitalAddress,
          'consultationFee': data['consultationFee'] ?? '0',
          'languages': data['languages'] ?? 'English',
          'image': data['image'] ?? '',
          'distance': distance, // Distance in km
          'distanceDisplay': distanceDisplay, // Formatted display text
        });
      }

      if (mounted) {
        setState(() {
          allDoctors = doctorsList;
          _applyFilter();
          isLoading = false;
        });
      }
    } catch (e) {
      print('Error fetching doctors: $e');
      if (mounted) {
        setState(() {
          isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading doctors: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _applyFilter() {
    if (!mounted) return;
    
    if (currentSearchQuery.isEmpty) {
      setState(() {
        filteredDoctors = allDoctors;
      });
    } else {
      final query = currentSearchQuery.toLowerCase();
      setState(() {
        filteredDoctors = allDoctors.where((doctor) {
          final name = (doctor['name'] as String).toLowerCase();
          final spec = (doctor['specialization'] as String).toLowerCase();
          final hosp = (doctor['hospitalName'] as String).toLowerCase();
          
          return name.contains(query) || 
                 spec.contains(query) || 
                 hosp.contains(query);
        }).toList();
      });
    }
  }

  void _onSearch(String query) {
    if (!mounted) return; // Check if widget is still mounted
    
    setState(() => currentSearchQuery = query);

    // Cancel previous timer if user is still typing
    if (_debounce?.isActive ?? false) _debounce!.cancel();

    // Wait 800ms after user stops typing to call AI
    _debounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return; // Check if still mounted
      
      if (query.isNotEmpty) {
        _analyzeSymptoms(query);
      } else {
        setState(() {
          filteredDoctors = allDoctors;
          aiSuggestedSpecialty = null;
        });
      }
    });
  }

  // Widget _buildLocationStatus() {
  //   if (userPosition == null) {
  //     return Container(
  //       margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  //       padding: const EdgeInsets.all(16),
  //       decoration: BoxDecoration(
  //         color: const Color(0xFFF8FAFC),
  //         borderRadius: BorderRadius.circular(16),
  //         border: Border.all(color: Colors.grey.shade200, width: 2),
  //         boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.1), blurRadius: 8)],
  //       ),
  //       child: Row(
  //         children: [
  //           const Icon(Icons.location_off, color: Colors.red, size: 28),
  //           const SizedBox(width: 12),
  //           const Expanded(
  //             child: Text(
  //               "Location Services Disabled",
  //               style: TextStyle(
  //                 color: Color(0xFF991B1B),
  //                 fontWeight: FontWeight.bold,
  //                 fontSize: 15,
  //               ),
  //             ),
  //           ),
  //         ],
  //       ),
  //     );
  //   }

  //   return Container(
  //     margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  //     padding: const EdgeInsets.all(16),
  //     decoration: BoxDecoration(
  //       color: const Color(0xFFF8FAFC),
  //       borderRadius: BorderRadius.circular(16),
  //       border: Border.all(color: Colors.grey.shade200, width: 2),
  //       boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.1), blurRadius: 8)],
  //     ),
  //     child: Row(
  //       children: [
  //         const Icon(Icons.location_on, color: Colors.green, size: 28),
  //         const SizedBox(width: 12),
  //         Expanded(
  //           child: Text(
  //             "Location Found: ${userPosition?.latitude}, ${userPosition?.longitude}",
  //             style: const TextStyle(
  //               color: Color(0xFF1E293B),
  //               fontWeight: FontWeight.bold,
  //               fontSize: 15,
  //             ),
  //           ),
  //         ),
  //       ],
  //     ),
  //   );
  // }

  Widget _buildEmergencyAlert() {
    if (!isEmergency || currentSearchQuery.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2), // Light red background
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.red.shade200, width: 2),
        boxShadow: [BoxShadow(color: Colors.red.withOpacity(0.1), blurRadius: 8)],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 28),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  "Urgent Medical Attention Required",
                  style: TextStyle(
                    color: Color(0xFF991B1B),
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            "Your symptoms suggest a potential emergency. Please stop using this app and call emergency services (102/108) or go to the nearest hospital immediately.",
            style: TextStyle(color: Color(0xFFB91C1C), fontSize: 13),
            textAlign: TextAlign.justify,
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                // Launch phone dialer for emergency services
                // You can use url_launcher package or implement platform-specific code
                print("🚨 EMERGENCY CALL TRIGGERED");
                // For now, show a snackbar - you should implement actual calling
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Dialing emergency services: 108'),
                      backgroundColor: Colors.red,
                      duration: Duration(seconds: 3),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.phone_in_talk, size: 18),
              label: const Text("Call Emergency Services Now"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiRecommendation() {
    if (currentSearchQuery.length < 3 || isAiAnalyzing || aiSuggestedSpecialty == null || aiSuggestedSpecialty!.isEmpty) {
      return const SizedBox.shrink();
    }

    // Map the suggestion to reasoning
    String reasoning = "matching your symptoms with the right specialist.";
    if (aiSuggestedSpecialty == 'Cardiology') {
      reasoning = "Chest-related symptoms often require a heart specialist.";
    } else if (aiSuggestedSpecialty == 'Neurology') {
      reasoning = "Nerve or headache symptoms are best evaluated by a Neurologist.";
    } else if (aiSuggestedSpecialty == 'Pediatrics') {
      reasoning = "We've found specialists focused on children's health.";
    } else if (aiSuggestedSpecialty == 'Dermatology') {
      reasoning = "Skin conditions are best treated by dermatology experts.";
    } else if (aiSuggestedSpecialty == 'Orthopedics') {
      reasoning = "Bone and joint issues require orthopedic specialization.";
    } else if (aiSuggestedSpecialty == 'Eye Care') {
      reasoning = "Vision concerns should be evaluated by eye care professionals.";
    } else if (aiSuggestedSpecialty == 'Dental') {
      reasoning = "Oral health issues are best handled by dental specialists.";
    }

    return _AnimatedAiBox(
      specialty: aiSuggestedSpecialty!,
      reasoning: reasoning,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Find Your Specialist', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        centerTitle: true,
        // 🌟 NON-SOLID GRADIENT APP BAR
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [  
                        Color(0xFFC084FC),Color(0xFFF3E8FF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _initLocationAndDoctors, // Pull to refresh to retry location
        child: Column(
          children: [
            _buildSearchBar(),
            // _buildLocationStatus(), // Show location status below search bar
            if (isAiAnalyzing) const LinearProgressIndicator(backgroundColor: Colors.transparent, valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF2563EB)), minHeight: 2),
            _buildEmergencyAlert(),
            _buildAiRecommendation(),
            Expanded(child: isLoading ? const Center(child: CircularProgressIndicator()) : _buildDoctorsList()),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey.withOpacity(0.1))),
      ),
      child: _AnimatedSearchBarGlow(
        isFocused: _searchFocusNode.hasFocus,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            // 🌟 NON-SOLID BACKGROUND FOR SEARCH INPUT - Glass-morphism effect
            gradient: LinearGradient(
              colors: [const Color(0xFFF8FAFC), const Color(0xFFEFF6FF).withOpacity(0.5)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: TextField(
            controller: searchController,
            focusNode: _searchFocusNode,
            decoration: InputDecoration(
              hintText: 'Enter symptoms (e.g. "headache")',
              hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
              prefixIcon: Padding(
                padding: const EdgeInsets.all(12.0),
                child: _GlowingSearchIcon(isFocused: _searchFocusNode.hasFocus),
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            onChanged: _onSearch,
          ),
        ),
      ),
    );
  }

  Widget _buildResultsCount() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${filteredDoctors.length} Doctor${filteredDoctors.length != 1 ? 's' : ''} Found',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (widget.selectedSpecialty != null) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF2563EB).withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.medical_services, size: 12, color: Color(0xFF2563EB)),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        widget.selectedSpecialty!,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0D9C29),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off,
            size: 60,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 12),
          Text(
            currentSearchQuery.isEmpty
                ? 'No doctors available'
                : 'No doctors found',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          if (currentSearchQuery.isNotEmpty)
            TextButton(
              onPressed: () {
                searchController.clear();
                _onSearch('');
              },
              child: const Text('Clear Search'),
            ),
        ],
      ),
    );
  }

  Widget _buildDoctorsList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: filteredDoctors.length,
      itemBuilder: (context, index) {
        final doctor = filteredDoctors[index];
        return _buildDoctorCard(doctor);
      },
    );
  }

  Widget _buildDoctorCard(Map<String, dynamic> doctor) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.grey.shade200, width: 1),
      ),
      child: InkWell(
        onTap: () {
          // Navigate to booking page with pre-selected doctor and hospital
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => BookAppointmentPage(
                patientId: widget.patientId,
                preSelectedDoctorId: doctor['id'] as String?,
                preSelectedHospitalId: doctor['hospitalId'] as String?,
                preSelectedDoctorName: doctor['name'] as String?,
                preSelectedHospitalName: doctor['hospitalName'] as String?,
                preSelectedSpecialization: doctor['specialization'] as String?,
              ),
            ),
          ).then((_) {
            // Refresh when coming back
            _fetchDoctors();
          });
        },
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Circular Avatar - Large like the image
                  CircleAvatar(
                    radius: 45,
                    backgroundColor: Colors.grey.shade200,
                    backgroundImage: (() {
                      try {
                        final imageData = doctor['image'];
                        if (imageData != null && imageData.toString().isNotEmpty) {
                          print('🔍 Doctor image data found: ${imageData.toString().substring(0, 50)}...');
                          if (imageData is String && imageData.length > 100) {
                            print('✅ Using Base64 image, length: ${imageData.length}');
                            return MemoryImage(base64Decode(imageData));
                          } else {
                            print('✅ Using URL image: $imageData');
                            return NetworkImage(imageData) as ImageProvider;
                          }
                        }
                        print('⚠️ No image data available');
                        return null;
                      } catch (e) {
                        print('❌ Error loading image: $e');
                        return null;
                      }
                    })(),
                    child: doctor['image'] == null || doctor['image'].toString().isEmpty
                        ? Icon(Icons.person, size: 40, color: Colors.grey.shade400)
                        : null,
                  ),
                  const SizedBox(width: 16),
                  // Text Content
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Dr. ${doctor['name']}",
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 4),
                        // Sub-specialty if available
                        if (doctor['subSpecialty'].toString().isNotEmpty)
                          Text(
                            "${doctor['subSpecialty']} ${doctor['specialization']}",
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade700,
                            ),
                          )
                        else
                          Text(
                            doctor['specialization'],
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        const SizedBox(height: 8),
                        // Exp and Fee Row
                        Row(
                          children: [
                            Text(
                              "Exp: ${doctor['experience']}+ yrs",
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 13,
                              ),
                            ),
                            const Text("  |  ", style: TextStyle(color: Colors.grey)),
                            Text(
                              "Fee: ₹${doctor['consultationFee']}",
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        // Languages
                        Text(
                          "Speaks: ${doctor['languages']}",
                          style: const TextStyle(
                            color: Colors.black87,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Location Badge - Light blue container with red pin
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF), // Light blue tint
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFDBEAFE), width: 1),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_on,
                      color: Color(0xFFEF4444), // Red pin
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        doctor['distanceDisplay'] != null && 
                        doctor['distanceDisplay'].toString().isNotEmpty
                            ? "${doctor['hospitalName']}, ${doctor['hospitalAddress']} (${doctor['distanceDisplay']})"
                            : "${doctor['hospitalName']}, ${doctor['hospitalAddress']}",
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF1E293B),
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// 🎨 Updated Animated AI Box with Glowing Glass-morphism
class _AnimatedAiBox extends StatefulWidget {
  final String specialty;
  final String reasoning;

  const _AnimatedAiBox({required this.specialty, required this.reasoning});

  @override
  State<_AnimatedAiBox> createState() => _AnimatedAiBoxState();
}

class _AnimatedAiBoxState extends State<_AnimatedAiBox> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Alignment> _topAlignment;
  late Animation<Alignment> _bottomAlignment;
  late Animation<double> _glowAnimation; // New animation for pulsing glow

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();

    // Pulse animation for the internal white glow
    _glowAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: ConstantTween<double>(0.7), weight: 1),
      TweenSequenceItem(tween: Tween<double>(begin: 0.7, end: 0.95), weight: 1),
      TweenSequenceItem(tween: Tween<double>(begin: 0.95, end: 0.7), weight: 1),
    ]).animate(_controller);
    
    _topAlignment = TweenSequence<Alignment>([
      TweenSequenceItem(tween: AlignmentTween(begin: Alignment.topLeft, end: Alignment.topRight), weight: 1),
      TweenSequenceItem(tween: AlignmentTween(begin: Alignment.topRight, end: Alignment.bottomRight), weight: 1),
      TweenSequenceItem(tween: AlignmentTween(begin: Alignment.bottomRight, end: Alignment.bottomLeft), weight: 1),
      TweenSequenceItem(tween: AlignmentTween(begin: Alignment.bottomLeft, end: Alignment.topLeft), weight: 1),
    ]).animate(_controller);

    _bottomAlignment = TweenSequence<Alignment>([
      TweenSequenceItem(tween: AlignmentTween(begin: Alignment.bottomRight, end: Alignment.bottomLeft), weight: 1),
      TweenSequenceItem(tween: AlignmentTween(begin: Alignment.bottomLeft, end: Alignment.topLeft), weight: 1),
      TweenSequenceItem(tween: AlignmentTween(begin: Alignment.topLeft, end: Alignment.topRight), weight: 1),
      TweenSequenceItem(tween: AlignmentTween(begin: Alignment.topRight, end: Alignment.bottomRight), weight: 1),
    ]).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(2.5), // Subtle border thickness
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              colors: [
                const Color(0xFF2563EB).withOpacity(0.8),
                const Color(0xFF60A5FA).withOpacity(0.4),
                const Color(0xFF8B5CF6).withOpacity(0.6), // Hint of purple for AI feel
              ],
              begin: _topAlignment.value,
              end: _bottomAlignment.value,
            ),
          ),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              // 🧪 The requested color logic: white with pulsing opacity
              color: Colors.white.withOpacity(_glowAnimation.value),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                // 🌟 The Glowing White Effect
                BoxShadow(
                  color: Colors.white.withOpacity(_glowAnimation.value),
                  blurRadius: 15,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ShaderMask(
                      shaderCallback: (bounds) => const LinearGradient(
                        colors: [Color(0xFF2563EB), Color(0xFF8B5CF6)],
                      ).createShader(bounds),
                      child: const Icon(Icons.auto_awesome, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      "HEALTH CONNECT AI",
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  "Consult a ${widget.specialty} Specialist",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.reasoning,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF475569),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// 🔍 Glowing Search Icon with Animated Shader Effect - Focus-Aware
class _GlowingSearchIcon extends StatefulWidget {
  final bool isFocused; // Track focus state
  
  const _GlowingSearchIcon({this.isFocused = false});

  @override
  State<_GlowingSearchIcon> createState() => _GlowingSearchIconState();
}

class _GlowingSearchIconState extends State<_GlowingSearchIcon> with SingleTickerProviderStateMixin {
  late AnimationController _iconController;
  late Animation<double> _glowValue;

  @override
  void initState() {
    super.initState();
    _iconController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3), // Initial slow speed
    )..repeat(reverse: true);

    _glowValue = Tween<double>(begin: 0.0, end: 1.0).animate(_iconController);
  }

  @override
  void didUpdateWidget(_GlowingSearchIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If focus status changed, speed up or slow down the animation
    if (widget.isFocused != oldWidget.isFocused) {
      _iconController.duration = widget.isFocused 
          ? const Duration(milliseconds: 800) // Fast speed when selected
          : const Duration(seconds: 3);       // Slow idle speed
      _iconController.repeat(reverse: true);   // Restart with new duration
    }
  }

  @override
  void dispose() {
    _iconController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _iconController,
      builder: (context, child) {
        return ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            colors: [
              const Color(0xFF2563EB),
              // If focused, make the purple "scan" line much brighter/whiter
              widget.isFocused 
                  ? const Color(0xFFA78BFA) 
                  : const Color(0xFF8B5CF6).withOpacity(0.8),
              const Color(0xFF2563EB),
            ],
            stops: [0.0, _glowValue.value, 1.0],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(bounds),
          child: Icon(
            Icons.search,
            color: Colors.white, 
            // Scale the icon slightly when focused
            size: widget.isFocused ? 26 : 24, 
          ),
        );
      },
    );
  }
}

// 🎨 Animated Border Glow for the Search Bar - Focus-Aware
class _AnimatedSearchBarGlow extends StatefulWidget {
  final Widget child;
  final bool isFocused; // Track if parent is selected

  const _AnimatedSearchBarGlow({required this.child, required this.isFocused});

  @override
  State<_AnimatedSearchBarGlow> createState() => _AnimatedSearchBarGlowState();
}

class _AnimatedSearchBarGlowState extends State<_AnimatedSearchBarGlow> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _glowAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2), // Slightly faster for a "live" feel
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Increase intensity ranges based on selection
    // Normal: 2.0 to 8.0 | Focused: 8.0 to 20.0
    double beginBlur = widget.isFocused ? 8.0 : 2.0;
    double endBlur = widget.isFocused ? 20.0 : 8.0;

    _glowAnimation = Tween<double>(begin: beginBlur, end: endBlur).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    return AnimatedBuilder(
      animation: _glowAnimation,
      builder: (context, child) {
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              // Same colors, higher opacity when focused
              color: Color.lerp(
                const Color(0xFF2563EB).withOpacity(widget.isFocused ? 0.6 : 0.3),
                const Color(0xFF8B5CF6).withOpacity(widget.isFocused ? 0.6 : 0.3),
                _controller.value,
              )!,
              width: widget.isFocused ? 2.0 : 1.5, // Thicker border when selected
            ),
            boxShadow: [
              BoxShadow(
                color: Color.lerp(
                  const Color(0xFF2563EB).withOpacity(widget.isFocused ? 0.3 : 0.1),
                  const Color(0xFF8B5CF6).withOpacity(widget.isFocused ? 0.3 : 0.1),
                  _controller.value,
                )!,
                blurRadius: _glowAnimation.value,
                spreadRadius: widget.isFocused ? 2.0 : 1.0, // Stronger spread
              ),
            ],
          ),
          child: widget.child,
        );
      },
    );
  }
}
