import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:health_connect/patient/book_appointment_page.dart';
import 'package:health_connect/patient/radiology_booking_page.dart';
import 'doctor_search_results_page.dart';
import 'all_specialties_page.dart';

class PatientHomePage extends StatefulWidget {
  final String patientId;

  const PatientHomePage({super.key, required this.patientId});

  @override
  State<PatientHomePage> createState() => _PatientHomePageState();
}

class _PatientHomePageState extends State<PatientHomePage> {
  String? currentLocation;
  bool isLoadingLocation = true;
  String _patientName = "User";
  List<Map<String, dynamic>> specializations = [];
  List<Map<String, dynamic>> medicalRecords = [];
  List<Map<String, dynamic>> _nearbyHospitals = [];
  bool _isLoadingHospitals = false;

  // Placeholder hospital images (you can replace with actual image URLs from Firestore)
  final List<String> _hospitalImages = [
    'https://images.unsplash.com/photo-1587351021759-3e566b9af923?w=400&h=200&fit=crop',
    'https://images.unsplash.com/photo-1519494026892-80bbd2d6fd0d?w=400&h=200&fit=crop',
    'https://images.unsplash.com/photo-1538108149393-fbbd81895907?w=400&h=200&fit=crop',
  ];

  final List<Map<String, dynamic>> categories = [
    {'name': 'General', 'icon': Icons.medical_services, 'color': const Color(0xFF2563EB)},
    {'name': 'Cardiology', 'icon': Icons.favorite, 'color': const Color(0xFFE53935)},
    {'name': 'Dental', 'icon': Icons.water_drop, 'color': const Color(0xFF2196F3)},
    {'name': 'Dermatology', 'icon': Icons.opacity, 'color': const Color(0xFFFF9800)},
    {'name': 'Pediatrics', 'icon': Icons.child_care, 'color': const Color(0xFF9C27B0)},
    {'name': 'Orthopedics', 'icon': Icons.accessibility, 'color': const Color(0xFF00BCD4)},
    {'name': 'Neurology', 'icon': Icons.psychology, 'color': const Color(0xFF3F51B5)},
    {'name': 'Eye Care', 'icon': Icons.visibility, 'color': const Color(0xFF0D9C78)},
  ];

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
    _fetchSpecializations();
    _fetchPatientName();
    _fetchMedicalRecords();
    _fetchNearbyHospitals();
  }

  @override
  void dispose() {
    super.dispose();
  }

  // Logic for location (kept same as your provided code)
  Future<void> _getCurrentLocation() async {
    if (!mounted) return;
    setState(() => isLoadingLocation = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) setState(() { currentLocation = 'Enable GPS'; isLoadingLocation = false; });
        return;
      }
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
          if (mounted) setState(() { currentLocation = 'Access denied'; isLoadingLocation = false; });
          return;
        }
      }
      Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.low);
      List<Placemark> placemarks = await placemarkFromCoordinates(position.latitude, position.longitude);
      if (placemarks.isNotEmpty && mounted) {
        Placemark place = placemarks.first;
        setState(() {
          currentLocation = '${place.locality ?? 'Your Area'}, ${place.administrativeArea ?? ''}';
          isLoadingLocation = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { currentLocation = 'Retry location'; isLoadingLocation = false; });
    }
  }

  Future<void> _fetchSpecializations() async {
    try {
      final snapshot = await FirebaseFirestore.instance.collection('doctors').where('status', isEqualTo: 'active').get();
      final specs = <String, int>{};
      for (var doc in snapshot.docs) {
        final spec = doc.data()['specialization']?.toString() ?? 'General';
        specs[spec] = (specs[spec] ?? 0) + 1;
      }
      setState(() {
        specializations = specs.entries.map((e) => {'name': e.key, 'count': e.value}).toList();
      });
    } catch (e) { debugPrint(e.toString()); }
  }

  Future<void> _fetchPatientName() async {
    try {
      var patientDoc = await FirebaseFirestore.instance.collection('patients').doc(widget.patientId).get();
      if (patientDoc.exists) {
        setState(() => _patientName = patientDoc.data()?['name'] ?? "Patient");
      } else {
        var userDoc = await FirebaseFirestore.instance.collection('patient_users').doc(widget.patientId).get();
        if (userDoc.exists) {
          final pId = userDoc.data()?['patientId'];
          patientDoc = await FirebaseFirestore.instance.collection('patients').doc(pId).get();
          setState(() => _patientName = patientDoc.data()?['name'] ?? "Patient");
        }
      }
    } catch (e) { debugPrint(e.toString()); }
  }

  Future<void> _fetchMedicalRecords() async {
    try {
      final diagnosesSnapshot = await FirebaseFirestore.instance.collection('treatments').where('patientId', isEqualTo: widget.patientId).orderBy('createdAt', descending: true).limit(5).get();
      if (mounted) {
        setState(() {
          medicalRecords = diagnosesSnapshot.docs.map((doc) => {
            'id': doc.id, ...doc.data(), 'date': (doc.data()['createdAt'] as Timestamp).toDate(),
          }).toList();
        });
      }
    } catch (e) { debugPrint(e.toString()); }
  }

  Future<void> _fetchNearbyHospitals() async {
    if (!mounted) return;
    
    try {
      // Get user's current location
      Position? userPosition;
      try {
        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.whileInUse ||
            permission == LocationPermission.always) {
          userPosition = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.low);
        }
      } catch (e) {
        debugPrint("Location permission error: $e");
      }

      // Fetch all active hospitals
      final snapshot = await FirebaseFirestore.instance
          .collection('accounts')
          .where('role', isEqualTo: 'hospital')
          .where('approved', isEqualTo: true)
          .get();

      List<Map<String, dynamic>> hospitalsWithDistance = [];
      
      for (var doc in snapshot.docs) {
        final data = doc.data();
        final GeoPoint? loc = data['location'] as GeoPoint?;
        
        if (loc != null && userPosition != null) {
          // Calculate distance in kilometers
          double distanceInKm = Geolocator.distanceBetween(
            userPosition.latitude,
            userPosition.longitude,
            loc.latitude,
            loc.longitude,
          ) / 1000;
          
          // Get hospital image from Firestore (Base64)
          String? imageUrl;
          final profileImageBase64 = data['profileImageBase64'];
          if (profileImageBase64 != null && profileImageBase64.isNotEmpty) {
            imageUrl = profileImageBase64;
          } else {
            // Use placeholder if no image
            imageUrl = _hospitalImages[hospitalsWithDistance.length % _hospitalImages.length];
          }
          
          hospitalsWithDistance.add({
            'id': doc.id,
            'name': data['hospitalName'] ?? 'Hospital',
            'address': data['address'] ?? 'Address unavailable',
            'location': loc,
            'distance': distanceInKm,
            'distanceString': distanceInKm.toStringAsFixed(1),
            'image': imageUrl,
            'isBase64': profileImageBase64 != null && profileImageBase64.isNotEmpty, // Flag to indicate Base64
          });
        } else {
          // Hospital without location or user location not available
          // Get hospital image from Firestore (Base64)
          String? imageUrl;
          final profileImageBase64 = data['profileImageBase64'];
          if (profileImageBase64 != null && profileImageBase64.isNotEmpty) {
            imageUrl = profileImageBase64;
          } else {
            // Use placeholder if no image
            imageUrl = _hospitalImages[hospitalsWithDistance.length % _hospitalImages.length];
          }
          
          hospitalsWithDistance.add({
            'id': doc.id,
            'name': data['hospitalName'] ?? 'Hospital',
            'address': data['address'] ?? 'Address unavailable',
            'location': loc,
            'distance': double.infinity,
            'distanceString': 'N/A',
            'image': imageUrl,
            'isBase64': profileImageBase64 != null && profileImageBase64.isNotEmpty, // Flag to indicate Base64
          });
        }
      }

      // Sort by distance and take top 10 nearest
      hospitalsWithDistance.sort((a, b) => 
        (a['distance'] as double).compareTo(b['distance'] as double)
      );

      if (mounted) {
        // Use single setState to avoid multiple rebuilds
        setState(() {
          _nearbyHospitals = hospitalsWithDistance.take(10).toList();
          _isLoadingHospitals = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching hospitals: $e");
      if (mounted) {
        // Single setState for error case too
        setState(() => _isLoadingHospitals = false);
      }
    }
  }

  Future<void> _openGoogleMaps(GeoPoint location) async {
    final String urlString = "http://maps.google.com/maps?q=${location.latitude},${location.longitude}";
    final Uri url = Uri.parse(urlString);
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 20),
              _buildSearchBar(), // Search bar with soft shadow design
              const SizedBox(height: 20),
              _buildLocationCard(),
              const SizedBox(height: 24),
              _buildBookServicesSection(),
              const SizedBox(height: 24),
              _buildSpecialtyGrid(),
              const SizedBox(height: 24),
              _buildNearestHospitalsSection(),
            ],
          ),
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text('Welcome,  ', style: TextStyle(fontSize: 16, color: Color(0xFF64748B))),
              Text(_patientName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
            ],
          ),
          const SizedBox(width: 48), // Placeholder for balance
        ],
      ),
    );
  }

  // ==========================================================
  // ============ SEARCH BAR WITH SOFT SHADOW =============
  // ==========================================================
  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 20,
              offset: const Offset(0, 10), // This creates that soft bottom shadow
            ),
          ],
        ),
        child: Card(
          elevation: 0, // We use the container shadow instead for a smoother look
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => DoctorSearchResultsPage(patientId: widget.patientId),
                ),
              );
            },
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              child: Row(
                children: [
                  const Icon(
                    Icons.search, 
                    color: Color(0xFF2196F3), // The bright blue from your image
                    size: 24,
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Text(
                      'Search doctors by specialization...',
                      style: TextStyle(
                        fontSize: 15, 
                        color: Colors.grey.shade500,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                    color: Colors.grey.shade300, // Very light grey arrow as seen in UI
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLocationCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: BorderSide(color: Colors.grey.shade200)),
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0xFF0D9C29).withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                child: isLoadingLocation
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.location_on, color: Color(0xFF0D9C29), size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Current Location', style: TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
                    Text(currentLocation ?? 'Getting location...', style: const TextStyle(fontSize: 14, color: Color(0xFF1E293B), fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              IconButton(icon: const Icon(Icons.refresh, size: 18), color: const Color(0xFF0D9C29), onPressed: isLoadingLocation ? null : _getCurrentLocation),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBookServicesSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Book a Service', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildServiceCard(title: 'Hospital Appointment', icon: Icons.local_hospital, color: const Color(0xFF0D9C29), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BookAppointmentPage(patientId: widget.patientId))))),
              const SizedBox(width: 16),
              Expanded(child: _buildServiceCard(title: 'Radiology Scans', icon: Icons.biotech, color: const Color(0xFF0D719C), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RadiologyBookingPage(patientId: widget.patientId))))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildServiceCard({required String title, required IconData icon, required Color color, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        height: 140,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.grey.shade100), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 5))]),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color, size: 28)),
            const SizedBox(height: 12),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E293B))),
          ],
        ),
      ),
    );
  }

  Widget _buildSpecialtyGrid() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Find a Doctor by Speciality', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
              IconButton(
                icon: Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey.shade400),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AllSpecialtiesPage(patientId: widget.patientId))),
              ),
            ],
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 0.85),
            itemCount: categories.length,
            itemBuilder: (context, index) => _buildCategoryCard(categories[index]),
          ),
         
        ],
      ),
    );
  }

  Widget _buildCategoryCard(Map<String, dynamic> category) {
    return InkWell(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DoctorSearchResultsPage(patientId: widget.patientId, selectedSpecialty: category['name']))),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: (category['color'] as Color).withOpacity(0.1), borderRadius: BorderRadius.circular(15)),
            child: Icon(category['icon'] as IconData, color: category['color'] as Color, size: 24),
          ),
          const SizedBox(height: 6),
          Text(category['name'] as String, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF1E293B))),
          
        ],
        
      ),
    );
  }

  Widget _buildNearestHospitalsSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Nearest Hospitals', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
              if (_nearbyHospitals.isNotEmpty)
                TextButton(
                  onPressed: () {
                    // Navigate to view all hospitals page
                    Navigator.push(
                      context, 
                      MaterialPageRoute(builder: (_) => _HospitalsListPage(patientId: widget.patientId, hospitals: _nearbyHospitals))
                    );
                  },
                  child: const Text('View All', style: TextStyle(fontSize: 14, color: Color(0xFF2196F3))),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_isLoadingHospitals)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_nearbyHospitals.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.grey, size: 20),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No hospitals found nearby. Enable location access to see nearest hospitals.',
                      style: TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                  ),
                ],
              ),
            )
          else
            // Horizontal scrollable list of small hospital cards
            SizedBox(
              height: 210,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _nearbyHospitals.length,
                itemBuilder: (context, index) {
                  final hospital = _nearbyHospitals[index];
                  return Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: _buildSmallHospitalCard(hospital),
                  );
                },
              ),
            ),
            const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildSmallHospitalCard(Map<String, dynamic> hospital) {
    final hasLocation = hospital['location'] != null;
    final distance = hospital['distance'];
    final isReachable = distance != null && distance != double.infinity;
    final imageUrl = hospital['image'] as String?;
    final isBase64 = hospital['isBase64'] as bool? ?? false;

    return SizedBox(
      width: 280,
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: Colors.white,
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => BookAppointmentPage(
                  patientId: widget.patientId,
                  preSelectedHospitalId: hospital['id'],
                  preSelectedHospitalName: hospital['name'],
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Small Image Container (110px height - half of card)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                child: Container(
                  height: 110,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                  ),
                  child: imageUrl != null && imageUrl.isNotEmpty
                      ? isBase64
                          ? Image.memory(
                              base64Decode(imageUrl),
                              fit: BoxFit.cover,
                              width: double.infinity,
                              errorBuilder: (context, error, stackTrace) {
                                return _buildSmallPlaceholderImage();
                              },
                            )
                          : Image.network(
                              imageUrl,
                              fit: BoxFit.cover,
                              width: double.infinity,
                              errorBuilder: (context, error, stackTrace) {
                                return _buildSmallPlaceholderImage();
                              },
                              loadingBuilder: (context, child, loadingProgress) {
                                if (loadingProgress == null) return child;
                                return Container(
                                  color: Colors.grey.shade200,
                                  child: const Center(
                                    child: SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    ),
                                  ),
                                );
                              },
                            )
                      : _buildSmallPlaceholderImage(),
                ),
              ),
              // Hospital Details
              Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            hospital['name'],
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E293B),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (hasLocation)
                          InkWell(
                            onTap: () {
                              _openGoogleMaps(hospital['location']);
                            },
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Icon(
                                Icons.directions_rounded,
                                size: 14,
                                color: Color(0xFF2196F3),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: Colors.grey.shade600,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            hospital['address'],
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (isReachable) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2196F3).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '${hospital['distanceString']} km',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF2196F3),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2196F3),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Book',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSmallPlaceholderImage() {
    return Container(
      color: Colors.grey.shade200,
      child: const Center(
        child: Icon(
          Icons.local_hospital,
          size: 32,
          color: Colors.grey,
        ),
      ),
    );
  }

  Widget _buildHospitalCard(Map<String, dynamic> hospital) {
    final hasLocation = hospital['location'] != null;
    final distance = hospital['distance'];
    final isReachable = distance != null && distance != double.infinity;
    final imageUrl = hospital['image'] as String?;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.only(bottom: 16),
      color: Colors.white,
      child: InkWell(
        onTap: () {
          // Navigate to book appointment with this hospital pre-selected
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => BookAppointmentPage(
                patientId: widget.patientId,
                preSelectedHospitalId: hospital['id'],
                preSelectedHospitalName: hospital['name'],
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hospital Image Container
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              child: Container(
                height: 160,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                ),
                child: imageUrl != null && imageUrl.isNotEmpty
                    ? Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        errorBuilder: (context, error, stackTrace) {
                          return _buildPlaceholderImage();
                        },
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            color: Colors.grey.shade200,
                            child: Center(
                              child: CircularProgressIndicator(
                                value: loadingProgress.expectedTotalBytes != null
                                    ? loadingProgress.cumulativeBytesLoaded /
                                        loadingProgress.expectedTotalBytes!
                                    : null,
                                strokeWidth: 2,
                              ),
                            ),
                          );
                        },
                      )
                    : _buildPlaceholderImage(),
              ),
            ),
            // Hospital Details
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hospital['name'],
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E293B),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: Colors.grey.shade600,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          hospital['address'],
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (isReachable) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2196F3).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.near_me,
                            size: 14,
                            color: const Color(0xFF2196F3),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${hospital['distanceString']} km away',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF2196F3),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (hasLocation)
                        InkWell(
                          onTap: () => _openGoogleMaps(hospital['location']),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.directions_rounded,
                                  size: 16,
                                  color: const Color(0xFF2196F3),
                                ),
                                const SizedBox(width: 4),
                                const Text(
                                  'Directions',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF2196F3),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2196F3),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.add_circle_outline,
                              size: 16,
                              color: Colors.white,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Book Now',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholderImage() {
    return Container(
      color: Colors.grey.shade200,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.local_hospital,
            size: 48,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 8),
          Text(
            'Hospital Image',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade500,
            ),
          ),
          
        ],
      ),
    );
  }
}

// Separate page for viewing all hospitals with full-size cards
class _HospitalsListPage extends StatefulWidget {
  final String patientId;
  final List<Map<String, dynamic>> hospitals;

  const _HospitalsListPage({
    required this.patientId,
    required this.hospitals,
  });

  @override
  State<_HospitalsListPage> createState() => _HospitalsListPageState();
}

class _HospitalsListPageState extends State<_HospitalsListPage> {
  late List<Map<String, dynamic>> _filteredHospitals;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _filteredHospitals = widget.hospitals;
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {
      final query = _searchController.text.toLowerCase();
      if (query.isEmpty) {
        _filteredHospitals = widget.hospitals;
      } else {
        _filteredHospitals = widget.hospitals.where((hospital) {
          final name = hospital['name'].toString().toLowerCase();
          return name.contains(query);
        }).toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('All Hospitals', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: const Color(0xFF2196F3),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search hospitals...',
                prefixIcon: const Icon(Icons.search, color: Color(0xFF2196F3)),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Color(0xFF2196F3)),
                        onPressed: () {
                          _searchController.clear();
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE0E0E0), width: 1),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF2196F3), width: 2),
                ),
              ),
              style: const TextStyle(fontSize: 14),
            ),
          ),
          // Results Count
          if (_searchController.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                '${_filteredHospitals.length} hospital${_filteredHospitals.length != 1 ? 's' : ''} found',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          // Hospital List
          Expanded(
            child: _filteredHospitals.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.search_off,
                          size: 64,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _searchController.text.isEmpty
                              ? 'Start typing to search'
                              : 'No hospitals found for "${_searchController.text}"',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _filteredHospitals.length,
                    itemBuilder: (context, index) {
                      final hospital = _filteredHospitals[index];
                      return _buildFullHospitalCard(context, hospital);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFullHospitalCard(BuildContext context, Map<String, dynamic> hospital) {
    final hasLocation = hospital['location'] != null;
    final distance = hospital['distance'];
    final isReachable = distance != null && distance != double.infinity;
    final imageUrl = hospital['image'] as String?;
    final isBase64 = hospital['isBase64'] as bool? ?? false;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.only(bottom: 16),
      color: Colors.white,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => BookAppointmentPage(
                patientId: widget.patientId,
                preSelectedHospitalId: hospital['id'],
                preSelectedHospitalName: hospital['name'],
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              child: Container(
                height: 160,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                ),
                child: imageUrl != null && imageUrl.isNotEmpty
                    ? isBase64
                        ? Image.memory(
                            base64Decode(imageUrl),
                            fit: BoxFit.cover,
                            width: double.infinity,
                            errorBuilder: (context, error, stackTrace) {
                              return _buildFullPlaceholderImage();
                            },
                          )
                        : Image.network(
                            imageUrl,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            errorBuilder: (context, error, stackTrace) {
                              return _buildFullPlaceholderImage();
                            },
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return Container(
                                color: Colors.grey.shade200,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    value: loadingProgress.expectedTotalBytes != null
                                        ? loadingProgress.cumulativeBytesLoaded /
                                            loadingProgress.expectedTotalBytes!
                                        : null,
                                    strokeWidth: 2,
                                  ),
                                ),
                              );
                            },
                          )
                    : _buildFullPlaceholderImage(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hospital['name'],
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E293B),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: Colors.grey.shade600,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          hospital['address'],
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (isReachable) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2196F3).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.near_me,
                            size: 14,
                            color: const Color(0xFF2196F3),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${hospital['distanceString']} km away',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF2196F3),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (hasLocation)
                        InkWell(
                          onTap: () => _openGoogleMapsForPatient(hospital['location']),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.directions_rounded,
                                  size: 16,
                                  color: Color(0xFF2196F3),
                                ),
                                const SizedBox(width: 4),
                                const Text(
                                  'Directions',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF2196F3),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2196F3),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.add_circle_outline,
                              size: 16,
                              color: Colors.white,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Book Now',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            
          ],
        ),
      ),
    );
  }

  Future<void> _openGoogleMapsForPatient(GeoPoint location) async {
    final String urlString = "http://maps.google.com/maps?q=${location.latitude},${location.longitude}";
    final Uri url = Uri.parse(urlString);
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  Widget _buildFullPlaceholderImage() {
    return Container(
      color: Colors.grey.shade200,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.local_hospital,
            size: 48,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 8),
          Text(
            'Hospital Image',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade500,
            ),
          ),
          
        ],
      ),
    );
  }
}