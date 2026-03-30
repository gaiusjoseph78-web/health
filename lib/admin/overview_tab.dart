import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class OverviewTab extends StatelessWidget {
  const OverviewTab({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Section
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF7C3AED), Color(0xFF6D28D9)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF7C3AED).withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.dashboard_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      "System Overview",
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                        letterSpacing: -0.5,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      "Monitor your system performance and statistics",
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 32),

          // Stats Grid Section - All 4 Cards in One Row
          SizedBox(
            height: 185,
            child: Row(
              children: const [
                Expanded(child: _TotalHospitalsCard()),
                SizedBox(width: 16),
                Expanded(child: _TotalPatientsCard()),
                SizedBox(width: 16),
                Expanded(child: _PendingApprovalsCard()),
                SizedBox(width: 16),
                Expanded(child: _ApprovedHospitalsCard()),
              ],
            ),
          ),

          const SizedBox(height: 40),

          // Recent Activity Section
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFF8FAFC),
                  Color(0xFFEFF6FF),
                  Color(0xFFF8FAFC),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFF3B82F6).withOpacity(0.2),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF3B82F6).withOpacity(0.1),
                  blurRadius: 15,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3B82F6).withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF3B82F6).withOpacity(0.2),
                          width: 1.5,
                        ),
                      ),
                      child: const Icon(
                        Icons.history_rounded,
                        color: Color(0xFF3B82F6),
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      "Recent Activity",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                _ActivityItem(
                  icon: Icons.add_circle_rounded,
                  gradientColors: const [Color(0xFF10B981), Color(0xFF059669)],
                  title: "New hospital registration request",
                  subtitle: "2 hours ago",
                ),
                const SizedBox(height: 10),

                _ActivityItem(
                  icon: Icons.check_circle_rounded,
                  gradientColors: const [Color(0xFF3B82F6), Color(0xFF2563EB)],
                  title: "Hospital approved by admin",
                  subtitle: "5 hours ago",
                ),
                const SizedBox(height: 10),

                _ActivityItem(
                  icon: Icons.edit_rounded,
                  gradientColors: const [Color(0xFF8B5CF6), Color(0xFF7C3AED)],
                  title: "Patient record updated",
                  subtitle: "1 day ago",
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ================= STAT CARDS =================

class _TotalHospitalsCard extends StatelessWidget {
  const _TotalHospitalsCard();

  @override
  Widget build(BuildContext context) {
    return _StatCard(
      title: "Total Hospitals",
      icon: Icons.local_hospital,
      gradientColors: [const Color(0xFF3B82F6), const Color(0xFF2563EB)],
      stream: FirebaseFirestore.instance
          .collection('accounts')
          .where('role', isEqualTo: 'hospital')
          .snapshots(),
    );
  }
}

class _ApprovedHospitalsCard extends StatelessWidget {
  const _ApprovedHospitalsCard();

  @override
  Widget build(BuildContext context) {
    return _StatCard(
      title: "Approved Hospitals",
      icon: Icons.verified,
      gradientColors: [const Color(0xFF10B981), const Color(0xFF059669)],
      stream: FirebaseFirestore.instance
          .collection('accounts')
          .where('role', isEqualTo: 'hospital')
          .where('approved', isEqualTo: true)
          .snapshots(),
    );
  }
}

class _PendingApprovalsCard extends StatelessWidget {
  const _PendingApprovalsCard();

  @override
  Widget build(BuildContext context) {
    return _StatCard(
      title: "Pending Approvals",
      icon: Icons.pending_actions,
      gradientColors: [const Color(0xFFF59E0B), const Color(0xFFD97706)],
      stream: FirebaseFirestore.instance
          .collection('accounts')
          .where('role', isEqualTo: 'hospital')
          .where('approved', isEqualTo: false)
          .where('profileSubmitted', isEqualTo: true)
          .snapshots(),
    );
  }
}

class _TotalPatientsCard extends StatelessWidget {
  const _TotalPatientsCard();

  @override
  Widget build(BuildContext context) {
    return _StatCard(
      title: "Total Patients",
      icon: Icons.people,
      gradientColors: [const Color(0xFF8B5CF6), const Color(0xFF7C3AED)],
      stream: FirebaseFirestore.instance.collection('patients').snapshots(),
    );
  }
}

// ================= GENERIC STAT CARD =================

class _StatCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Color>? gradientColors;
  final Stream<QuerySnapshot> stream;

  const _StatCard({
    required this.title,
    required this.icon,
    this.gradientColors,
    required this.stream,
  });

  @override
  Widget build(BuildContext context) {
    final useGradient = gradientColors != null && gradientColors!.isNotEmpty;
    final mainColor = gradientColors![0];

    return Container(
      width: 260,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: StreamBuilder<QuerySnapshot>(
          stream: stream,
          builder: (context, snapshot) {
            final count = snapshot.hasData ? snapshot.data!.docs.length : 0;

            return Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Colors.white, const Color(0xFFF8FAFC)],
                ),
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: useGradient
                              ? LinearGradient(
                                  colors: gradientColors!,
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                )
                              : null,
                          color: !useGradient
                              ? mainColor.withOpacity(0.1)
                              : null,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: useGradient
                              ? [
                                  BoxShadow(
                                    color: gradientColors![0].withOpacity(0.3),
                                    blurRadius: 10,
                                    offset: const Offset(0, 5),
                                  ),
                                ]
                              : null,
                        ),
                        child: Icon(
                          icon,
                          color: useGradient ? Colors.white : mainColor,
                          size: 28,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.green.shade50,
                              Colors.green.shade100,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.trending_up_rounded,
                          color: Colors.green.shade700,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    count.toString(),
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// ================= ACTIVITY ITEM =================

class _ActivityItem extends StatelessWidget {
  final IconData? icon;
  final List<Color>? gradientColors;
  final String title;
  final String subtitle;

  const _ActivityItem({
    this.icon,
    this.gradientColors,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final useGradient = gradientColors != null && gradientColors!.isNotEmpty;
    final mainColor = gradientColors != null ? gradientColors![0] : Colors.grey;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          if (icon != null)
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white,
                gradient: useGradient
                    ? LinearGradient(
                        colors: gradientColors!,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                borderRadius: BorderRadius.circular(8),
                boxShadow: useGradient
                    ? [
                        BoxShadow(
                          color: gradientColors![0].withOpacity(0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        ),
                      ]
                    : null,
              ),
              child: Icon(icon, color: useGradient ? Colors.white : mainColor, size: 18),
            )
          else
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: mainColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: mainColor.withOpacity(0.4),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
            ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF334155),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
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
// the admin done