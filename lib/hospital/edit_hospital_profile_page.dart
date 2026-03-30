import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class EditHospitalProfilePage extends StatefulWidget {
  const EditHospitalProfilePage({super.key});

  @override
  State<EditHospitalProfilePage> createState() => _EditHospitalProfilePageState();
}

class _EditHospitalProfilePageState extends State<EditHospitalProfilePage> {
  final _formKey = GlobalKey<FormState>();
  
  // Controllers
  final nameController = TextEditingController();
  final addressController = TextEditingController();
  final phoneController = TextEditingController();
  final emailController = TextEditingController();
  final yearController = TextEditingController();
  final bedsController = TextEditingController();
  final specialtiesController = TextEditingController();
  final coordinatesController = TextEditingController();

  String? district;
  String? hospitalType;
  
  // Location
  GeoPoint? location;
  String? locationAddress;
  bool isLoadingLocation = false;

  // Images
  PlatformFile? profileImage;
  PlatformFile? certificateImage;
  PlatformFile? sealSignImage;
  List<PlatformFile> galleryImages = [];

  // Existing images from Firestore (Base64)
  String? existingProfileImage;
  String? existingCertificateImage;
  String? existingSealSignImage;
  List<String> existingGalleryImages = [];
  
  bool _isUploadingHospitalImage = false;

  bool isLoading = true;
  bool isSaving = false;

  final districts = [
    "Ernakulam", "Thrissur", "Kozhikode", "Trivandrum", "Palakkad",
    "Kannur", "Kollam", "Kottayam", "Malappuram", "Pathanamthitta",
  ];

  final hospitalTypes = [
    "Multi-Specialty Hospital", "General Hospital", "Specialty Clinic",
    "Diagnostic Center", "Dental Clinic", "Eye Care Center",
    "Orthopedic Center", "Cardiac Center", "Pediatric Hospital", "Maternity Hospital",
  ];

  @override
  void initState() {
    super.initState();
    _loadHospitalData();
  }

  @override
  void dispose() {
    nameController.dispose();
    addressController.dispose();
    phoneController.dispose();
    emailController.dispose();
    yearController.dispose();
    bedsController.dispose();
    specialtiesController.dispose();
    coordinatesController.dispose();
    super.dispose();
  }

  Future<void> _loadHospitalData() async {
    setState(() => isLoading = true);
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final doc = await FirebaseFirestore.instance.collection('accounts').doc(uid).get();

      if (doc.exists) {
        final data = doc.data()!;
        nameController.text = data['hospitalName'] ?? '';
        addressController.text = data['address'] ?? '';
        phoneController.text = data['phone'] ?? '';
        emailController.text = data['email'] ?? '';
        yearController.text = data['establishedYear']?.toString() ?? '';
        bedsController.text = data['numberOfBeds']?.toString() ?? '';
        district = data['district'];
        hospitalType = data['hospitalType'];
        
        // Load Location
        if (data.containsKey('location')) {
          location = data['location'] as GeoPoint?;
          if (location != null) {
            coordinatesController.text = '${location!.latitude}, ${location!.longitude}';
          }
        }
        locationAddress = data['locationAddress'];
        
        existingProfileImage = data['profileImageBase64'];
        existingCertificateImage = data['certificateBase64'];
        existingSealSignImage = data['sealSignBase64'];
        existingGalleryImages = List<String>.from(data['galleryImages'] ?? []);
      }
    } catch (e) {
      print("Error loading data: $e");
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> getCurrentLocation() async {
    setState(() => isLoadingLocation = true);
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      
      if (permission == LocationPermission.whileInUse || permission == LocationPermission.always) {
        final position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
        setState(() {
          location = GeoPoint(position.latitude, position.longitude);
          coordinatesController.text = '${position.latitude}, ${position.longitude}';
        });

        final placemarks = await placemarkFromCoordinates(position.latitude, position.longitude);
        if (placemarks.isNotEmpty) {
          final place = placemarks.first;
          setState(() {
            locationAddress = '${place.name}, ${place.locality}, ${place.postalCode}';
            if (addressController.text.isEmpty) addressController.text = locationAddress!;
          });
        }
      }
    } catch (e) {
      print("Location error: $e");
    } finally {
      setState(() => isLoadingLocation = false);
    }
  }

  // Pick and upload hospital image (same as doctor profile)
  Future<void> _pickAndUploadHospitalImage() async {
    try {
      setState(() => _isUploadingHospitalImage = true);
      
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );

      if (result == null) {
        setState(() => _isUploadingHospitalImage = false);
        return; // User cancelled
      }

      final PlatformFile pickedFile = result.files.first;
      
      // Store the image bytes
      setState(() {
        profileImage = pickedFile;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 12),
                Text('Photo selected: ${pickedFile.name}'),
              ],
            ),
            backgroundColor: const Color(0xFF2563EB),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print("❌ Upload Error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error, color: Colors.white),
                const SizedBox(width: 12),
                Expanded(child: Text('Failed to select image: ${e.toString()}')),
              ],
            ),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingHospitalImage = false);
    }
  }

  void setManualLocation(String coordsText) {
    try {
      final parts = coordsText.split(',').map((s) => s.trim()).toList();
      if (parts.length != 2) throw Exception('Use format: latitude, longitude');
      setState(() {
        location = GeoPoint(double.parse(parts[0]), double.parse(parts[1]));
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Coordinates Set!'), backgroundColor: Colors.green));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }

  Future<void> saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    // 🔴 FIX: If location object is null but text field has data, parse it now
    if (location == null && coordinatesController.text.isNotEmpty) {
      final parts = coordinatesController.text.split(',');
      if (parts.length == 2) {
        try {
          location = GeoPoint(double.parse(parts[0].trim()), double.parse(parts[1].trim()));
        } catch (e) { print("Parse error: $e"); }
      }
    }

    if (location == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please set hospital location'), backgroundColor: Colors.orange));
      return;
    }

    setState(() => isSaving = true);
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final updateData = <String, dynamic>{
        "hospitalName": nameController.text.trim(),
        "address": addressController.text.trim(),
        "phone": phoneController.text.trim(),
        "email": emailController.text.trim(),
        "establishedYear": int.tryParse(yearController.text) ?? 0,
        "numberOfBeds": int.tryParse(bedsController.text) ?? 0,
        "district": district,
        "hospitalType": hospitalType,
        "location": location, // ✅ SAVING AS GEOPOINT
        "locationAddress": locationAddress,
        "updatedAt": FieldValue.serverTimestamp(),
      };

      // Handle Image Base64 strings...
      if (profileImage != null) {
        updateData['profileImageBase64'] = base64Encode(profileImage!.bytes!);
      } else if (existingProfileImage == null) updateData['profileImageBase64'] = null; // Clear if no image
      
      if (certificateImage != null) updateData['certificateBase64'] = base64Encode(certificateImage!.bytes!);
      if (sealSignImage != null) updateData['sealSignBase64'] = base64Encode(sealSignImage!.bytes!);

      // ✅ Use Set with Merge to ensure field creation
      await FirebaseFirestore.instance
          .collection('accounts')
          .doc(uid)
          .set(updateData, SetOptions(merge: true));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ Profile saved successfully'), backgroundColor: Colors.green));
        Navigator.pop(context);
      }
    } catch (e) {
      print("Save error: $e");
    } finally {
      setState(() => isSaving = false);
    }
  }

  // --- UI Build Helpers ---

  Widget _buildCard({required String title, required IconData icon, required Widget child}) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: Colors.grey.shade200)),
      child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: const Color(0xFF2563EB), size: 20),
          const SizedBox(width: 12),
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 20),
        child,
      ])),
    );
  }

  Widget _buildTextField({required TextEditingController controller, required String label, required IconData icon, TextInputType? keyboardType}) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Hospital Profile'), backgroundColor: Colors.white, foregroundColor: Colors.black, elevation: 0),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              _buildCard(
                title: 'Hospital Location',
                icon: Icons.location_on,
                child: Column(
                  children: [
                    ElevatedButton.icon(
                      onPressed: isLoadingLocation ? null : getCurrentLocation,
                      icon: const Icon(Icons.my_location),
                      label: Text(isLoadingLocation ? 'Fetching GPS...' : 'Get Current GPS Location'),
                      style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: coordinatesController,
                      label: 'Manual Coordinates (Lat, Lng)',
                      icon: Icons.map,
                    ),
                    TextButton(onPressed: () => setManualLocation(coordinatesController.text), child: const Text("Apply Manual Coordinates")),
                  ],
                ),
              ),
              _buildCard(
                title: 'Basic Info',
                icon: Icons.info,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Hospital Image Upload Section
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.photo_camera_outlined, color: Colors.grey.shade600),
                              const SizedBox(width: 8),
                              Text(
                                'Hospital Photo',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Center(
                            child: Stack(
                              children: [
                                CircleAvatar(
                                  radius: 60,
                                  backgroundColor: Colors.grey.shade200,
                                  backgroundImage: profileImage != null
                                      ? MemoryImage(profileImage!.bytes!)
                                      : existingProfileImage != null && existingProfileImage!.isNotEmpty
                                          ? MemoryImage(base64Decode(existingProfileImage!)) as ImageProvider
                                          : null,
                                  child: (profileImage == null && (existingProfileImage == null || existingProfileImage!.isEmpty))
                                      ? Icon(Icons.business, size: 60, color: Colors.grey.shade400)
                                      : null,
                                ),
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: _isUploadingHospitalImage ? null : _pickAndUploadHospitalImage,
                                      borderRadius: BorderRadius.circular(20),
                                      child: Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF2563EB),
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withOpacity(0.2),
                                              blurRadius: 4,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                        child: _isUploadingHospitalImage
                                            ? const SizedBox(
                                                width: 20,
                                                height: 20,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                                ),
                                              )
                                            : const Icon(
                                                Icons.camera_alt_rounded,
                                                color: Colors.white,
                                                size: 20,
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDBEAFE),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFF1E40AF).withOpacity(0.2)),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.info_outline, color: const Color(0xFF1E40AF), size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Tap camera icon to select hospital photo from gallery',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: const Color(0xFF1E40AF),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (profileImage != null)
                            const SizedBox(height: 12),
                          if (profileImage != null)
                            Text(
                              'Photo selected! It will be saved when you click Update.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.green.shade700,
                                fontWeight: FontWeight.w500,
                              ),
                              textAlign: TextAlign.center,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(controller: nameController, label: 'Hospital Name', icon: Icons.business),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: isSaving ? null : saveProfile,
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB)),
                  child: isSaving ? const CircularProgressIndicator(color: Colors.white) : const Text("SAVE CHANGES", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}