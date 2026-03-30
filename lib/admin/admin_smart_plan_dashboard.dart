import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class AdminSmartPlanDashboard extends StatefulWidget {
  const AdminSmartPlanDashboard({super.key});

  @override
  State<AdminSmartPlanDashboard> createState() => _AdminSmartPlanDashboardState();
}

class _AdminSmartPlanDashboardState extends State<AdminSmartPlanDashboard> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text("Plan Analytics", style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: const Color(0xFF7C3AED),
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('patient_plans').snapshots(), // Removed orderBy to avoid index issues
        builder: (context, snapshot) {
          // Handle connection state
          if (snapshot.connectionState == ConnectionState.waiting) {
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
                  Text("Error Loading Plan Analytics", 
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(snapshot.error.toString(), 
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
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

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.analytics_outlined, size: 80, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  Text("No Plans Activated Yet", 
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text("Activations will appear here", 
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                  ),
                ],
              ),
            );
          }

          final totalSubscribers = snapshot.data?.docs.length ?? 0;
          double totalRevenue = 0;
          
          // Calculate total revenue from snapshot
          for (var doc in snapshot.data!.docs) {
            totalRevenue += (doc['amount'] ?? 0).toDouble();
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- TOP STATS CARDS ---
                Row(
                  children: [
                    _buildStatCard("Total Revenue", "₹${totalRevenue.toStringAsFixed(0)}", Icons.account_balance_wallet, Colors.green),
                    const SizedBox(width: 16),
                    _buildStatCard("Active Users", totalSubscribers.toString(), Icons.people_alt, Colors.blue),
                  ],
                ),
                
                const SizedBox(height: 30),
                
                // --- PLAN PERFORMANCE SECTION ---
                Text("Plan Performance", style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                const SizedBox(height: 12),
                _buildPlanPerformanceList(),
                
                const SizedBox(height: 30),
                
                // --- RECENT PAYMENTS SECTION ---
                Text("Recent Payments", style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                const SizedBox(height: 12),

                // --- RECENT PAYMENTS LIST ---
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: snapshot.data!.docs.length > 10 ? 10 : snapshot.data!.docs.length, // Show last 10
                  itemBuilder: (context, index) {
                    final data = snapshot.data!.docs[index].data() as Map<String, dynamic>;
                    final DateTime date = (data['activatedAt'] as Timestamp).toDate();

                    return Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFF7C3AED).withOpacity(0.1),
                          child: const Icon(Icons.payment, color: Color(0xFF7C3AED), size: 20),
                        ),
                        title: FutureBuilder<DocumentSnapshot>(
                          future: FirebaseFirestore.instance.collection('patients').doc(data['patientId']).get(),
                          builder: (context, pSnap) {
                            String name = "Loading...";
                            
                            if (pSnap.connectionState == ConnectionState.waiting) {
                              name = "Loading...";
                            } else if (pSnap.hasError || !pSnap.hasData || !pSnap.data!.exists) {
                              name = "User";
                            } else {
                              // Safely get name field
                              final data = pSnap.data!.data() as Map<String, dynamic>?;
                              name = data?['name'] ?? "Patient";
                            }
                            
                            return Text(name, style: const TextStyle(fontWeight: FontWeight.bold));
                          },
                        ),
                        subtitle: Text(DateFormat('dd MMM yyyy, hh:mm a').format(date)),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text("₹${data['amount']}", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green, fontSize: 16)),
                            const Text("Paid", style: TextStyle(fontSize: 10, color: Colors.grey)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 12),
            Text(title, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
            const SizedBox(height: 4),
            Text(value, style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
          ],
        ),
      ),
    );
  }

  Widget _buildPlanPerformanceList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('patient_plans').snapshots(),
      builder: (context, snapshot) {
        // Handle loading
        if (!snapshot.hasData || snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        // Handle error
        if (snapshot.hasError) {
          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Center(
              child: Column(
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 48),
                  const SizedBox(height: 12),
                  Text("Error loading plans", 
                    style: GoogleFonts.inter(
                      color: Colors.grey.shade600,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final plans = snapshot.data!.docs;

        // Handle empty state
        if (plans.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Center(
              child: Text("No plans created yet", 
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ),
          );
        }

        // Calculate subscribers per plan from the same data
        Map<String, int> planSubscribers = {};
        for (var doc in plans) {
          final planId = doc.id;
          final subscriberCount = planSubscribers[planId] ?? 0;
          planSubscribers[planId] = subscriberCount + 1;
        }

        // Calculate total subscribers
        final totalSubscribers = planSubscribers.values.fold(0, (sum, count) => sum + count);

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: plans.length,
          itemBuilder: (context, index) {
            final plan = plans[index];
            final planData = plan.data() as Map<String, dynamic>;
            final planId = plan.id;
            final subscriberCount = planSubscribers[planId] ?? 0;
            final planName = planData['description'] ?? "SmartCare Plan";
            final amount = planData['amount'] ?? 0;

            // Calculate percentage
            final percentage = totalSubscribers > 0 
                ? (subscriberCount / totalSubscribers * 100) 
                : 0.0;

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            planName.length > 40 ? '${planName.substring(0, 40)}...' : planName,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            "₹$amount • $subscriberCount subscriber${subscriberCount != 1 ? 's' : ''}",
                            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          "${percentage.toStringAsFixed(1)}%",
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: const Color(0xFF7C3AED),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "of total",
                          style: TextStyle(color: Colors.grey.shade500, fontSize: 10),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
