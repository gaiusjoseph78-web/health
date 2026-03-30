import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'dart:async';
import 'add_treatement_page.dart';

class HospitalAppointmentsPage extends StatefulWidget {
  final String hospitalId;

  const HospitalAppointmentsPage({super.key, required this.hospitalId});

  @override
  State<HospitalAppointmentsPage> createState() => _HospitalAppointmentsPageState();
}

class _HospitalAppointmentsPageState extends State<HospitalAppointmentsPage> {
  String _selectedFilter = 'upcoming'; // upcoming, completed, cancelled
  String? _selectedDoctorId;
  List<Map<String, dynamic>> _doctors = [];
  Timer? _expiredCheckTimer;
  
  // Search functionality with debouncing
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  Timer? _debounceTimer;
  
  // Metrics state
  int _totalAppointments = 0;
  int _completedAppointments = 0;
  int _pendingAppointments = 0;
  double _efficiencyPercentage = 0.0;
  
  // Performance optimization: Cache for metrics to avoid recalculation
  DateTime? _lastMetricsCalculation;
  static const Duration _metricsCacheDuration = Duration(minutes: 5);
  
  // Pagination states
  int _currentPage = 1;
  static const int _itemsPerPage = 20;

  @override
  void initState() {
    super.initState();
    _fetchDoctors();
    _calculateMetrics(); // Calculate initial metrics
    _expiredCheckTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      _checkAndCancelExpiredAppointments();
      _calculateMetrics(); // Recalculate metrics every minute
    });
  }

  // Calculate real-time metrics from Firestore with caching
  Future<void> _calculateMetrics() async {
    // Check if we have cached metrics that are still valid
    final now = DateTime.now();
    if (_lastMetricsCalculation != null && 
        now.difference(_lastMetricsCalculation!) < _metricsCacheDuration) {
      return; // Use cached values
    }

    try {
      // OPTIMIZED: Fetch only necessary fields by using limited query
      final snapshot = await FirebaseFirestore.instance
          .collection('appointments')
          .where('hospitalId', isEqualTo: widget.hospitalId)
          .get();

      final allAppointments = snapshot.docs;
      final total = allAppointments.length;
      
      // Optimized counting using single pass
      int completed = 0;
      int pending = 0;
      
      for (var doc in allAppointments) {
        final status = (doc.data()['status'] ?? '').toString().toLowerCase();
        if (status == 'completed') {
          completed++;
        } else if (status == 'scheduled') {
          pending++;
        }
      }
      
      final efficiency = total > 0 ? (completed / total * 100) : 0.0;

      if (mounted) {
        setState(() {
          _totalAppointments = total;
          _completedAppointments = completed;
          _pendingAppointments = pending;
          _efficiencyPercentage = efficiency;
          _lastMetricsCalculation = now; // Update cache timestamp
        });
      }
    } catch (e) {
      print('Error calculating metrics: $e');
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounceTimer?.cancel();
    _expiredCheckTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkAndCancelExpiredAppointments() async {
    try {
      final now = DateTime.now();
      final snapshot = await FirebaseFirestore.instance
          .collection('appointments')
          .where('hospitalId', isEqualTo: widget.hospitalId)
          .where('status', isEqualTo: 'Scheduled')
          .get();

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final appointmentDate = (data['appointmentDate'] as Timestamp).toDate();
        final appointmentTime = data['appointmentTime'] as String;
        final timeFormat = DateFormat('hh:mm a');
        final timeOnly = timeFormat.parse(appointmentTime);

        final appointmentDateTime = DateTime(
          appointmentDate.year,
          appointmentDate.month,
          appointmentDate.day,
          timeOnly.hour,
          timeOnly.minute,
        );

        if (appointmentDateTime.isBefore(now)) {
          await FirebaseFirestore.instance
              .collection('appointments')
              .doc(doc.id)
              .update({'status': 'Cancelled'});
        }
      }
      if (mounted) setState(() {});
    } catch (e) {
      print('Error: $e');
    }
  }

  // Cache for doctors to avoid refetching
  DateTime? _lastDoctorsFetch;
  static const Duration _doctorsCacheDuration = Duration(minutes: 10);

  Future<void> _fetchDoctors() async {
    // Check cache first
    final now = DateTime.now();
    if (_lastDoctorsFetch != null && 
        now.difference(_lastDoctorsFetch!) < _doctorsCacheDuration &&
        _doctors.isNotEmpty) {
      return; // Use cached doctors
    }

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('doctors')
          .where('hospitalId', isEqualTo: widget.hospitalId)
          .orderBy('name') // OPTIMIZED: Order at query level for consistent results
          .get();

      setState(() {
        _doctors = snapshot.docs.map((doc) {
          final data = doc.data();
          return {'id': doc.id, 'name': data['name'] ?? 'Unknown Doctor'};
        }).toList();
        _lastDoctorsFetch = now; // Update cache timestamp
      });
    } catch (e) {
      print('Error fetching doctors: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // MAIN APPOINTMENT CANVAS
          Expanded(
            flex: 3,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(),
                  const SizedBox(height: 32),
                  _buildSessionGrid(),
                ],
              ),
            ),
          ),

          // OVERVIEW SIDEBAR
          Container(
            width: 320,
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(left: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            padding: const EdgeInsets.all(24),
            child: _buildRightSidebar(),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Search Bar
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: TextField(
            controller: _searchController,
            onChanged: (value) {
              // Cancel previous timer
              _debounceTimer?.cancel();
              
              // Debounce search - wait 300ms after typing stops
              _debounceTimer = Timer(const Duration(milliseconds: 300), () {
                if (mounted) {
                  setState(() {
                    _searchQuery = value.toLowerCase().trim();
                    _currentPage = 1; // Reset pagination on search
                  });
                }
              });
            },
            decoration: InputDecoration(
              hintText: 'Search by time, notes, patient ID, doctor ID, or status...',
              prefixIcon: const Icon(Icons.search, color: Color(0xFF64748B)),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, color: Color(0xFF64748B)),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _searchQuery = '';
                        });
                      },
                    )
                  : null,
            ),
            style: const TextStyle(fontSize: 14, color: Color(0xFF1E293B)),
          ),
        ),
        const SizedBox(height: 24),
        // Filter tabs
        _buildTabSelector(),
      ],
    );
  }

  Widget _buildTabSelector() {
    return Container(
      decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(12)),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: ['Upcoming', 'Completed', 'Cancelled'].map((tab) {
          bool isSelected = _selectedFilter == tab.toLowerCase();
          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedFilter = tab.toLowerCase();
                _currentPage = 1; // Reset to first page when filter changes
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                boxShadow: isSelected ? [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4)] : [],
              ),
              child: Text(
                tab,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF64748B),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSessionGrid() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('appointments')
          .where('hospitalId', isEqualTo: widget.hospitalId)
          .snapshots(), // Removed orderBy to avoid index issues - we sort client-side
      builder: (context, snapshot) {
        // Handle loading state
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        // Handle errors
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 64, color: Colors.red),
                const SizedBox(height: 16),
                const Text(
                  'Error Loading Appointments',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  snapshot.error.toString(),
                  style: const TextStyle(color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () => setState(() {}),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          );
        }

        var allDocs = snapshot.data!.docs;

        // OPTIMIZED: Use Set for O(1) lookups instead of multiple where clauses
        final validStatuses = _selectedFilter == 'upcoming' 
            ? {'scheduled'} 
            : {_selectedFilter};

        // OPTIMIZED: Fast single-pass filtering
        final filteredDocs = <QueryDocumentSnapshot>[];
        
        for (var doc in allDocs) {
          // Doctor filter - fast check
          if (_selectedDoctorId != null && doc['doctorId'] != _selectedDoctorId) {
            continue;
          }
          
          // Status filter - fast check
          final statusRaw = doc['status'];
          final status = statusRaw?.toString().toLowerCase() ?? 'scheduled';
          if (!validStatuses.contains(status)) {
            continue;
          }
          
          // Search filter - optimized
          if (_searchQuery.isNotEmpty) {
            bool matchesSearch = false;
            
            try {
              // Quick checks using direct field access with safe defaults
              final docData = doc.data() as Map<String, dynamic>;
              
              // Check each field efficiently
              if ((docData['appointmentTime'] ?? '').toString().toLowerCase().contains(_searchQuery)) {
                matchesSearch = true;
              } else if ((docData['notes'] ?? '').toString().toLowerCase().contains(_searchQuery)) {
                matchesSearch = true;
              } else if ((docData['patientId'] ?? '').toString().toLowerCase().contains(_searchQuery)) {
                matchesSearch = true;
              } else if ((docData['doctorId'] ?? '').toString().toLowerCase().contains(_searchQuery)) {
                matchesSearch = true;
              } else if ((docData['hospitalId'] ?? '').toString().toLowerCase().contains(_searchQuery)) {
                matchesSearch = true;
              } else if ((docData['status'] ?? '').toString().toLowerCase().contains(_searchQuery)) {
                matchesSearch = true;
              }
            } catch (e) {
              // On error, include the document
              matchesSearch = true;
            }
            
            if (!matchesSearch) {
              continue;
            }
          }
          
          filteredDocs.add(doc);
        }

        // OPTIMIZED: Sort by date first, then by time
        final timeFormat = DateFormat('hh:mm a');
        
        filteredDocs.sort((a, b) {
          try {
            // Get dates - handle both 'appointmentDate' and 'date' fields
            DateTime? dateA, dateB;
            
            if (a['appointmentDate'] != null) {
              dateA = (a['appointmentDate'] as Timestamp).toDate();
            } else if (a['date'] != null) {
              dateA = (a['date'] as Timestamp).toDate();
            }
            
            if (b['appointmentDate'] != null) {
              dateB = (b['appointmentDate'] as Timestamp).toDate();
            } else if (b['date'] != null) {
              dateB = (b['date'] as Timestamp).toDate();
            }
            
            // If both have dates, compare dates first
            if (dateA != null && dateB != null) {
              final dateComparison = dateB.compareTo(dateA); // Descending
              if (dateComparison != 0) return dateComparison;
              
              // Same date - compare times
              final timeA = a['appointmentTime'] as String?;
              final timeB = b['appointmentTime'] as String?;
              
              if (timeA != null && timeB != null) {
                final parsedA = timeFormat.parseStrict(timeA);
                final parsedB = timeFormat.parseStrict(timeB);
                
                final minutesA = parsedA.hour * 60 + parsedA.minute;
                final minutesB = parsedB.hour * 60 + parsedB.minute;
                
                return minutesB.compareTo(minutesA); // Descending
              }
              return 0;
            }
            
            // Fallback: sort by document ID for consistency
            return a.id.compareTo(b.id);
          } catch (e) {
            print('⚠️ Error sorting appointments: $e');
            return 0;
          }
        });

        // Apply pagination
        final startIndex = (_currentPage - 1) * _itemsPerPage;
        final endIndex = (startIndex + _itemsPerPage > filteredDocs.length) 
            ? filteredDocs.length 
            : startIndex + _itemsPerPage;
        
        final paginatedDocs = filteredDocs.sublist(
          startIndex.clamp(0, filteredDocs.length),
          endIndex.clamp(0, filteredDocs.length),
        );

        // Split into sessions
        List<QueryDocumentSnapshot> morning = [];
        List<QueryDocumentSnapshot> afternoon = [];

        for (var doc in paginatedDocs) {
          final timeStr = doc['appointmentTime'] as String;
          final hour = int.parse(timeStr.split(':')[0]);
          final isPM = timeStr.toLowerCase().contains('pm');
          
          if (!isPM && hour >= 8 && hour < 12) {
            morning.add(doc);
          } else if (isPM || (hour >= 12 && hour < 17)) {
            afternoon.add(doc);
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _buildSessionColumn("MORNING SESSION • 08:00 - 12:00", morning, Colors.orange)),
                const SizedBox(width: 24),
                Expanded(child: _buildSessionColumn("AFTERNOON SESSION • 13:00 - 17:00", afternoon, Colors.blue)),
              ],
            ),
            // OPTIMIZED: Pagination controls
            if (filteredDocs.length > _itemsPerPage) ...[
              const SizedBox(height: 24),
              Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      onPressed: _currentPage > 1 
                          ? () => setState(() => _currentPage--)
                          : null,
                      icon: const Icon(Icons.chevron_left),
                      tooltip: 'Previous Page',
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Page $_currentPage of ${((filteredDocs.length - 1) / _itemsPerPage).ceil()}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      onPressed: _currentPage < ((filteredDocs.length - 1) / _itemsPerPage).ceil()
                          ? () => setState(() => _currentPage++)
                          : null,
                      icon: const Icon(Icons.chevron_right),
                      tooltip: 'Next Page',
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildSessionColumn(String title, List<QueryDocumentSnapshot> list, Color dotColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(radius: 4, backgroundColor: dotColor),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B), letterSpacing: 1.1)),
          ],
        ),
        const SizedBox(height: 20),
        if (list.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                "No appointments for this session",
                style: TextStyle(color: Colors.grey, fontSize: 14),
              ),
            ),
          )
        else
          ...list.map((doc) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _AppointmentCard(
                  key: ValueKey(doc.id),
                  appointmentId: doc.id,
                  appointmentData: doc.data() as Map<String, dynamic>,
                  hospitalId: widget.hospitalId,
                ),
              )),
      ],
    );
  }

  Widget _buildRightSidebar() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("DAILY OVERVIEW", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B))),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(child: _buildStatCard(
              "EFFICIENCY", 
              "${_efficiencyPercentage.toStringAsFixed(1)}%", 
              _calculateEfficiencyTrend(), 
              const Color(0xFF1E40AF), 
              Colors.white
            )),
            const SizedBox(width: 12),
            Expanded(child: _buildStatCard(
              "PENDING", 
              _pendingAppointments.toString().padLeft(2, '0'), 
              null, 
              const Color(0xFFF1F5F9), 
              const Color(0xFF1E293B)
            )),
          ],
        ),
        const SizedBox(height: 24),
        _buildOccupancyCard(),
        const SizedBox(height: 24),
        // _buildExpansionCard(),
      ],
    );
  }

  // Calculate efficiency trend (comparison with previous period)
  String _calculateEfficiencyTrend() {
    // For now, show a simple trend based on current efficiency
    if (_efficiencyPercentage >= 90) return "+Excellent";
    if (_efficiencyPercentage >= 75) return "+Good";
    if (_efficiencyPercentage >= 50) return "Average";
    return "- Needs Attention";
  }

  Widget _buildStatCard(String label, String value, String? trend, Color bg, Color text) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: text.withOpacity(0.7))),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: text)),
          if (trend != null) Text(trend, style: TextStyle(fontSize: 10, color: text.withOpacity(0.8))),
        ],
      ),
    );
  }

  Widget _buildOccupancyCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(border: Border.all(color: const Color(0xFFF1F5F9)), borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Ward Occupancy", style: TextStyle(fontWeight: FontWeight.bold)),
              Text("View Map", style: TextStyle(fontSize: 12, color: Colors.blue, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: const LinearProgressIndicator(value: 0.85, minHeight: 8, backgroundColor: Color(0xFFF1F5F9), color: Color(0xFF10B981)),
          ),
          const SizedBox(height: 12),
          const Text("\"Critical overflow in Pediatrics expected by 18:00.\"", style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Color(0xFF64748B))),
        ],
      ),
    );
  }

  // Widget _buildExpansionCard() {
  //   return Container(
  //     height: 180,
  //     width: double.infinity,
  //     decoration: BoxDecoration(
  //       borderRadius: BorderRadius.circular(20),
  //       image: const DecorationImage(
  //         image: NetworkImage("https://images.unsplash.com/photo-1519494026892-80bbd2d6fd0d?w=400"), 
  //         fit: BoxFit.cover,
  //       ),
  //     ),
  //     child: Container(
  //       decoration: BoxDecoration(
  //         borderRadius: BorderRadius.circular(20),
  //         gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black.withOpacity(0.8)]),
  //       ),
  //       padding: const EdgeInsets.all(16),
  //       child: const Column(
  //         mainAxisAlignment: MainAxisAlignment.end,
  //         crossAxisAlignment: CrossAxisAlignment.start,
  //         children: [
  //           Text("North Wing Expansion", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
  //           SizedBox(height: 4),
  //           Text("Opens Q4 2026", style: TextStyle(color: Colors.white70, fontSize: 12)),
  //         ],
  //       ),
  //     ),
  //   );
  // }
}

class _AppointmentCard extends StatefulWidget {
  final String appointmentId;
  final Map<String, dynamic> appointmentData;
  final String hospitalId;

  const _AppointmentCard({
    super.key,
    required this.appointmentId,
    required this.appointmentData,
    required this.hospitalId,
  });

  @override
  State<_AppointmentCard> createState() => _AppointmentCardState();
}

class _AppointmentCardState extends State<_AppointmentCard> {
  bool _isExpanded = false;
  String? _patientName;
  String? _doctorName;
  bool _isLoading = false;
  
  // Additional patient details
  String? _patientAge;
  String? _patientGender;
  String? _patientPhone;
  String? _patientEmail;
  String? _message;

  // Static cache to prevent redundant Firestore calls across different cards
  static final Map<String, String> _nameCache = {};
  static final Map<String, Map<String, dynamic>> _patientDetailsCache = {};
  static final Map<String, String> _doctorCache = {};

  @override
  void initState() {
    super.initState();
    _fetchPatientDetails();
    _fetchDoctorName();
  }

  Future<void> _fetchPatientDetails() async {
    final patientId = widget.appointmentData['patientId'];
    if (patientId == null || patientId.isEmpty) {
      setState(() {
        _patientName = "No ID Provided";
        _isLoading = false;
      });
      return;
    }

    // Check cache first
    if (_patientDetailsCache.containsKey(patientId)) {
      final cached = _patientDetailsCache[patientId]!;
      if (mounted) {
        setState(() {
          _patientName = cached['name'] ?? "Unknown Patient";
          _patientAge = cached['age'];
          _patientGender = cached['gender'];
          _patientPhone = cached['phone'];
          _patientEmail = cached['email'];
          _isLoading = false;
        });
      }
      return;
    }

    if (mounted) setState(() => _isLoading = true);

    try {
      Map<String, dynamic>? patientData;

      var doc = await FirebaseFirestore.instance
          .collection('patients')
          .doc(patientId)
          .get();

      if (doc.exists) {
        patientData = doc.data();
      } else {
        var userDoc = await FirebaseFirestore.instance
            .collection('patient_users')
            .doc(patientId)
            .get();
        if (userDoc.exists) {
          patientData = userDoc.data();
        }
      }

      if (mounted) {
        if (patientData != null) {
          // Cache the data
          _patientDetailsCache[patientId] = patientData;
          
          setState(() {
            _patientName = patientData?['name'] ?? "Unknown Patient";
            _patientAge = patientData?['age']?.toString();
            _patientGender = patientData?['gender'] as String?;
            _patientPhone = patientData?['phone'] as String?;
            _patientEmail = patientData?['email'] as String?;
            _isLoading = false;
          });
        } else {
          setState(() => _isLoading = false);
        }
      }
    } catch (e) {
      debugPrint('Error fetching patient details: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchDoctorName() async {
    final doctorId = widget.appointmentData['doctorId'];
    if (doctorId == null || doctorId.isEmpty) {
      setState(() => _doctorName = "Not Assigned");
      return;
    }

    // Check cache
    if (_doctorCache.containsKey(doctorId)) {
      if (mounted) setState(() => _doctorName = _doctorCache[doctorId]);
      return;
    }

    try {
      final doc = await FirebaseFirestore.instance
          .collection('doctors')
          .doc(doctorId)
          .get();

      if (mounted) {
        final name = doc.data()?['name'] ?? "Unknown Doctor";
        _doctorCache[doctorId] = name;
        setState(() => _doctorName = name);
      }
    } catch (e) {
      debugPrint('Error fetching doctor name: $e');
      if (mounted) setState(() => _doctorName = "Unknown Doctor");
    }
  }

  // --- UPDATED CANCEL LOGIC WITH REASON ---
  Future<void> _cancelAppointment() async {
    final TextEditingController reasonController = TextEditingController();

    bool confirm =
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text("Cancel Appointment"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Please provide a reason for cancellation:"),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: "e.g., Doctor unavailable, Emergency...",
                    hintStyle: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade400,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text("Go Back"),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text(
                  "Confirm Cancel",
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ) ??
        false;

    if (confirm) {
      try {
        await FirebaseFirestore.instance
            .collection('appointments')
            .doc(widget.appointmentId)
            .update({
              'status': 'Cancelled',
              'cancellationReason': reasonController.text.trim().isEmpty
                  ? "No reason provided"
                  : reasonController.text.trim(),
              'cancelledAt': FieldValue.serverTimestamp(),
            });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Appointment has been cancelled."),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        debugPrint("Error updating cancellation: $e");
      }
    }

    reasonController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.appointmentData['status'] ?? 'Scheduled';
    final time = widget.appointmentData['appointmentTime'] ?? '--:--';

    Color statusColor = const Color(0xFF2563EB);
    if (status.toLowerCase() == 'completed') statusColor = Colors.green;
    if (status.toLowerCase() == 'cancelled') statusColor = Colors.red;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
            leading: CircleAvatar(
              backgroundColor: statusColor.withOpacity(0.1),
              child: Icon(Icons.person, color: statusColor, size: 20),
            ),
            title: _isLoading
                ? Container(width: 100, height: 10, color: Colors.grey.shade200)
                : Text(
                    _patientName ?? 'Loading...',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
            subtitle: Text("$time - ${status.toLowerCase()}"),
            trailing: Icon(_isExpanded ? Icons.expand_less : Icons.expand_more),
            onTap: () => setState(() => _isExpanded = !_isExpanded),
          ),

          if (_isExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.95),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Divider(),
                    const SizedBox(height: 12),
                    
                    // Patient Details Section
                    _buildSectionTitle("PATIENT INFORMATION"),
                    const SizedBox(height: 8),
                    _buildDetailRow(Icons.person, "Name", _patientName ?? "Loading..."),
                    if (_patientAge != null && _patientAge!.isNotEmpty) 
                      _buildDetailRow(Icons.cake, "Age", _patientAge!),
                    if (_patientGender != null && _patientGender!.isNotEmpty)
                      _buildDetailRow(Icons.male, "Gender", _patientGender!),
                    if (_patientPhone != null && _patientPhone!.isNotEmpty)
                      _buildDetailRow(Icons.phone, "Phone", _patientPhone!),
                    if (_patientEmail != null && _patientEmail!.isNotEmpty)
                      _buildDetailRow(Icons.email, "Email", _patientEmail!),
                    
                    const SizedBox(height: 16),
                    
                    // Doctor Information
                    _buildSectionTitle("ASSIGNED DOCTOR"),
                    const SizedBox(height: 8),
                    _buildDetailRow(Icons.medical_services, "Doctor", _doctorName ?? "Loading..."),
                    
                    const SizedBox(height: 16),
                    
                    // Appointment Message (if any)
                    if (widget.appointmentData['message'] != null && 
                        widget.appointmentData['message'].toString().isNotEmpty) ...[
                      _buildSectionTitle("PATIENT MESSAGE"),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(maxHeight: 150),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        child: SingleChildScrollView(
                          child: Text(
                            widget.appointmentData['message'].toString(),
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.blue.shade900,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    
                    // Action Buttons
                    if (status.toLowerCase() == 'scheduled') ...[
                      _actionButton(
                        label: "Complete & Add Treatment",
                        icon: Icons.add_task,
                        color: Colors.green,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AddTreatmentPage(
                                patientId: widget.appointmentData['patientId'],
                                hospitalId: widget.hospitalId,
                                appointmentId: widget.appointmentId,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      _actionButton(
                        label: "Cancel Appointment",
                        icon: Icons.cancel_outlined,
                        color: Colors.red,
                        onTap: _cancelAppointment,
                      ),
                    ] else
                      Center(
                        child: Text(
                          "This appointment is $status",
                          style: const TextStyle(
                            fontStyle: FontStyle.italic,
                            color: Colors.grey,
                            fontSize: 14,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildShimmerLoader() {
    return Container(
      width: 120,
      height: 14,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }

  Widget _actionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color.withOpacity(0.5)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            color: const Color(0xFF2563EB),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 12,
            color: Color(0xFF64748B),
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 18,
            color: const Color(0xFF94A3B8),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF94A3B8),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF1E293B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
