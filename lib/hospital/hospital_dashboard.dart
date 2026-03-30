import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

// Your Page Imports
import 'hospital_overview_tab.dart';
import 'add_patient_page.dart';
import 'add_doctor_page.dart';
import 'manage_doctors_page.dart'; // Added Manage Doctors page
// Debug page
import 'data_requests_tab.dart';
import 'package:health_connect/hospital/patient_records_tab_wrapper.dart';
import 'package:health_connect/hospital/shared_patient_records_page.dart';
import 'package:health_connect/hospital/hospital_appointments_page.dart';
import 'package:health_connect/web/hospital_login_page.dart';
// Radiology Module Imports
import 'hospital_radiology_assignment_page.dart';
import 'hospital_radiology_bookings_page.dart';
import 'hospital_scan_management_page.dart';
import 'hospital_radiology_schedule_page.dart';

class HospitalDashboard extends StatefulWidget {
  const HospitalDashboard({super.key});

  @override
  State<HospitalDashboard> createState() => _HospitalDashboardState();
}

class _HospitalDashboardState extends State<HospitalDashboard> {
  int _currentIndex = 0;
  final User? user = FirebaseAuth.instance.currentUser;

  // Sidebar Menu Configuration
  final List<Map<String, dynamic>> _menuItems = [
    {
      'title': 'Overview',
      'icon': Icons.dashboard_outlined,
      'active': Icons.dashboard,
    },
    {
      'title': 'Patient Records',
      'icon': Icons.folder_outlined,
      'active': Icons.folder,
    },
    {
      'title': 'Add Patient',
      'icon': Icons.person_add_outlined,
      'active': Icons.person_add,
    },
    {
      'title': 'Manage Doctors',  // NEW: Manage Doctors menu item
      'icon': Icons.people_outline,
      'active': Icons.people,
    },
    {
      'title': 'Add Doctor',
      'icon': Icons.medical_services_outlined,
      'active': Icons.medical_services,
    },
    {
      'title': 'Appointments',
      'icon': Icons.event_available_outlined,
      'active': Icons.event_available,
    },
    {
      'title': 'Radiology',
      'icon': Icons.biotech_outlined,
      'active': Icons.biotech,
      'submenu': [
        {'title': 'Assign Radiology', 'icon': Icons.assignment_add},
        {'title': 'Bookings', 'icon': Icons.list_alt},
        {'title': 'Schedule Configuration', 'icon': Icons.calendar_month},
        {'title': 'Available Scans', 'icon': Icons.medical_information},
      ],
    },
    {
      'title': 'Data Requests',
      'icon': Icons.swap_horiz_outlined,
      'active': Icons.swap_horiz,
    },
    {
      'title': 'Shared Records',
      'icon': Icons.cloud_done_outlined,
      'active': Icons.cloud_done,
    },
  ];

  List<Widget> _pages = [];
  bool _isRadiologyExpanded = false; // Track if radiology menu is expanded
  int _radiologySubIndex =
      0; // Track which radiology submenu item is selected (default first)

  Future<void> logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const HospitalLoginPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Initialize pages dynamically
    // Note: Index 5 (Radiology) is intentionally left as placeholder - handled by submenu
    _pages = [
      const HospitalOverviewTab(),       // Index 0
      const PatientRecordsTabWrapper(),  // Index 1
      const AddPatientPage(),            // Index 2
      const ManageDoctorsPage(),         // Index 3 - NEW: Manage Doctors
      const AddDoctorPage(),             // Index 4
      HospitalAppointmentsPage(hospitalId: user!.uid), // Index 5
      const Center(child: Text('Radiology - Use submenu')), // Index 6 - Placeholder
      const DataRequestsTab(),           // Index 7
      const SharedPatientRecordsPage(),  // Index 8
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Responsive layout based on screen width
          if (constraints.maxWidth > 1200) {
            // Large desktop - use fixed sidebar with max-width content
            return Row(
              children: [
                _buildSidebar(),
                Expanded(child: _buildMainContent(constraints: constraints)),
              ],
            );
          } else if (constraints.maxWidth > 800) {
            // Tablet/Desktop - responsive sidebar
            return Row(
              children: [
                SizedBox(width: 240, child: _buildSidebar()),
                Expanded(child: _buildMainContent(constraints: constraints)),
              ],
            );
          } else {
            // Mobile - drawer navigation
            return _buildMobileLayout();
          }
        },
      ),
    );
  }

  Widget _buildMainContent({required BoxConstraints constraints}) {
    return Column(
      children: [
        _buildTopAppBar(),
        Expanded(
          child: Container(
            margin: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: _getCurrentPage(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _getCurrentPage() {
    // Check if Radiology menu item is selected (index 6) and expanded
    if (_currentIndex == 6 && _isRadiologyExpanded) {
      final hospitalId = user!.uid;
      print('🔍 DEBUG: Radiology submenu - subIndex=$_radiologySubIndex, hospitalId=$hospitalId');
      switch (_radiologySubIndex) {
        case 0:
          print('✅ Loading: Assign Radiology');
          return HospitalRadiologyAssignmentPage(hospitalId: hospitalId);
        case 1:
          print('✅ Loading: Bookings');
          return HospitalRadiologyBookingsPage(hospitalId: hospitalId);
        case 2:
          print('✅ Loading: Schedule Configuration');
          return HospitalRadiologySchedulePage(hospitalId: hospitalId);
        case 3:
          print('✅ Loading: Available Scans');
          return HospitalScanManagementPage(hospitalId: hospitalId);
        default:
          print('⚠️ No match for subIndex: $_radiologySubIndex');
          return const Center(child: Text('Select a radiology option'));
      }
    }

    // For non-radiology items or when radiology not expanded
    // Skip radiology page slot (index 6) since it's handled by submenu
    if (_currentIndex < _pages.length) {
      // Adjust index to skip the radiology placeholder
      int pageIndex = _currentIndex;
      if (_currentIndex > 6) {
        // Shift index to account for radiology being in the array
        pageIndex = _currentIndex;
      }
      
      if (pageIndex >= 0 && pageIndex < _pages.length) {
        return _pages[pageIndex];
      }
    }

    return const Center(child: Text('Page not found'));
  }

  Widget _buildMobileLayout() {
    final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();

    // Get current title (including radiology submenu)
    String currentTitle = _menuItems[_currentIndex]['title'];
    if (_currentIndex == 6 && _isRadiologyExpanded) {
      final submenu = _menuItems[_currentIndex]['submenu'] as List<dynamic>;
      if (_radiologySubIndex < submenu.length) {
        currentTitle = submenu[_radiologySubIndex]['title'];
      }
    }

    return Scaffold(
      key: scaffoldKey,
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(currentTitle),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.menu),
          onPressed: () => scaffoldKey.currentState?.openDrawer(),
        ),
      ),
      drawer: Drawer(child: _buildSidebar()),
      body: _getCurrentPage(), // Use _getCurrentPage() instead of _pages[_currentIndex]
    );
  }

  Widget _buildSidebar() {
    const Color primaryBlue = Color(0xFF2563EB);
    const Color softBlueBg = Color(0xFFDBEAFE);

    return Container(
      width: 280,
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 20,
            offset: const Offset(2, 0),
          ),
        ],
      ),
      child: Column(
        children: [
          // Brand/Hospital Header
          Container(
            padding: const EdgeInsets.all(24.0),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF2563EB), Color(0xFF1E40AF)],
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.local_hospital_rounded,
                    size: 24,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        FirebaseAuth.instance.currentUser?.email
                                ?.split('@')
                                .first ??
                            'Hospital',
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Hospital Admin',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Menu Items
          Expanded(
            child: ListView.builder(
              itemCount: _menuItems.length,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              itemBuilder: (context, index) {
                bool isActive = _currentIndex == index;
                final menuItem = _menuItems[index];
                final hasSubmenu = menuItem.containsKey('submenu');

                // Build the parent menu item widget
                Widget buildParentMenuItem() {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            if (hasSubmenu) {
                              // Toggle radiology menu expansion
                              if (_isRadiologyExpanded &&
                                  _currentIndex == index) {
                                _isRadiologyExpanded = false;
                              } else {
                                _isRadiologyExpanded = true;
                                _currentIndex = index;
                              }
                            } else {
                              _currentIndex = index;
                            }
                          });
                        },
                        borderRadius: BorderRadius.circular(12),
                        hoverColor: primaryBlue.withOpacity(0.05),
                        highlightColor: primaryBlue.withOpacity(0.1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: isActive && !hasSubmenu
                                ? softBlueBg
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: (isActive && !hasSubmenu)
                                ? Border.all(
                                    color: primaryBlue.withOpacity(0.2),
                                    width: 1.5,
                                  )
                                : null,
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: (isActive && !hasSubmenu)
                                      ? primaryBlue.withOpacity(0.1)
                                      : Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  isActive
                                      ? _menuItems[index]['active']
                                      : _menuItems[index]['icon'],
                                  color: isActive
                                      ? primaryBlue
                                      : Colors.grey.shade600,
                                  size: 19,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _menuItems[index]['title'],
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    fontWeight: isActive
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                    color: isActive
                                        ? primaryBlue
                                        : Colors.grey.shade700,
                                  ),
                                ),
                              ),
                              if (hasSubmenu)
                                Icon(
                                  _isRadiologyExpanded && _currentIndex == index
                                      ? Icons.keyboard_arrow_up
                                      : Icons.keyboard_arrow_down,
                                  color: primaryBlue,
                                  size: 18,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }

                // If has submenu and is expanded, show parent + submenu items
                if (hasSubmenu &&
                    _isRadiologyExpanded &&
                    _currentIndex == index) {
                  final submenu = menuItem['submenu'] as List<dynamic>;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      buildParentMenuItem(),
                      // Submenu items
                      ...submenu.asMap().entries.map((entry) {
                        final subIndex = entry.key;
                        final subItem = entry.value as Map<String, dynamic>;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 4, left: 20),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                setState(() {
                                  _radiologySubIndex = subIndex;
                                  _isRadiologyExpanded = true; // Keep expanded
                                  _currentIndex = index; // Ensure radiology is selected
                                });
                              },
                              borderRadius: BorderRadius.circular(8),
                              hoverColor: primaryBlue.withOpacity(0.05),
                              highlightColor: primaryBlue.withOpacity(0.1),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: _radiologySubIndex == subIndex
                                      ? primaryBlue.withOpacity(0.08)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                  border: _radiologySubIndex == subIndex
                                      ? Border.all(
                                          color: primaryBlue.withOpacity(0.3),
                                          width: 1,
                                        )
                                      : null,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      subItem['icon'] as IconData,
                                      size: 16,
                                      color: _radiologySubIndex == subIndex
                                          ? primaryBlue
                                          : Colors.grey.shade600,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        subItem['title'] as String,
                                        style: GoogleFonts.inter(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                          color: _radiologySubIndex == subIndex
                                              ? primaryBlue
                                              : Colors.grey.shade700,
                                        ),
                                      ),
                                    ),
                                    if (_radiologySubIndex == subIndex)
                                      Icon(
                                        Icons.check_circle,
                                        size: 16,
                                        color: primaryBlue,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  );
                }

                // Regular menu item (no submenu or not expanded)
                return buildParentMenuItem();
              },
            ),
          ),

          // Logout Button
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: logout,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Logout'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopAppBar() {
    const Color primaryBlue = Color(0xFF2563EB);

    return Container(
      height: 80,
      padding: const EdgeInsets.symmetric(horizontal: 32),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _menuItems[_currentIndex]['title'],
                  style: GoogleFonts.inter(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                Text(
                  'Manage your ${_menuItems[_currentIndex]['title'].toLowerCase()}',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: primaryBlue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              _menuItems[_currentIndex]['active'],
              color: primaryBlue,
              size: 28,
            ),
          ),
        ],
      ),
    );
  }
}
