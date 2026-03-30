import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:health_connect/core/notification_service.dart';

class SmartCarePlanPage extends StatefulWidget {
  const SmartCarePlanPage({super.key});

  @override
  State<SmartCarePlanPage> createState() => _SmartCarePlanPageState();
}

class _SmartCarePlanPageState extends State<SmartCarePlanPage> {
  final amountController = TextEditingController();
  final descriptionController = TextEditingController();
  final durationController = TextEditingController();

  String selectedDurationType = "days"; // minutes / hours / days
  bool loading = false;

  @override
  void initState() {
    super.initState();
    _deactivateExpiredPlans(); // Auto-cleanup expired plans on page load
  }

  // ==========================================================
  // ============== AUTO-DEACTIVATE EXPIRED PLANS =============
  // ==========================================================
  
  Future<void> _deactivateExpiredPlans() async {
    try {
      final now = Timestamp.now();
      
      // Get all plans that are 'active' but 'expiresAt' has passed
      final expiredSnap = await FirebaseFirestore.instance
          .collection('patient_plans')
          .where('status', isEqualTo: 'active')
          .where('expiresAt', isLessThan: now)
          .get();

      if (expiredSnap.docs.isNotEmpty) {
        WriteBatch batch = FirebaseFirestore.instance.batch();

        for (var doc in expiredSnap.docs) {
          batch.update(doc.reference, {'status': 'expired'});
        }

        await batch.commit();
        print("${expiredSnap.docs.length} plans automatically deactivated.");
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                "${expiredSnap.docs.length} expired plan(s) auto-deactivated",
                style: GoogleFonts.inter(color: Colors.white),
              ),
              backgroundColor: Colors.orange.shade700,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      print("Error deactivating plans: $e");
    }
  }

  // ---------------- SAVE PLAN ----------------

  Future<void> savePlan() async {
    final durationValue = int.tryParse(durationController.text);

    if (amountController.text.isEmpty ||
        descriptionController.text.isEmpty ||
        durationValue == null ||
        durationValue <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Fill all fields correctly",
            style: GoogleFonts.inter(color: Colors.white),
          ),
          backgroundColor: Colors.red.shade700,
        ),
      );
      return;
    }

    setState(() => loading = true);

    try {
      final hospitalId = FirebaseAuth.instance.currentUser!.uid;

      // -------- CALCULATE EXPIRY --------
      DateTime now = DateTime.now();
      DateTime expiry;

      if (selectedDurationType == "minutes") {
        expiry = now.add(Duration(minutes: durationValue));
      } else if (selectedDurationType == "hours") {
        expiry = now.add(Duration(hours: durationValue));
      } else {
        expiry = now.add(Duration(days: durationValue));
      }

      final data = {
        "amount": int.parse(amountController.text.trim()),
        "description": descriptionController.text.trim(),
        "createdByHospitalId": hospitalId,
        "createdAt": Timestamp.fromDate(now),
        "expiresAt": Timestamp.fromDate(expiry),
        "status": "active",
      };

      await FirebaseFirestore.instance
          .collection('patient_plans')
          .add(data);

      // Send notification to all patients about new smart plan
      try {
        final notificationService = NotificationService();
        await notificationService.createSmartPlanNotificationChannel();
        
        // Show immediate notification for testing
        await notificationService.showSmartPlanNotification(
          planId: data['createdByHospitalId']?.toString() ?? '',
          title: '🎉 New SmartCare Plan Available!',
          body: 'A new smart care plan worth ₹${data['amount']} has been issued. Check it out now!',
        );
        
        print('Smart plan notification sent successfully');
      } catch (notifError) {
        print('Error sending notifications: $notifError');
        // Continue even if notification fails
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "SmartCarePlan created successfully",
            style: GoogleFonts.inter(color: Colors.white),
          ),
          backgroundColor: Colors.green.shade700,
        ),
      );

      // -------- CLEAR FORM AFTER SAVE --------
      amountController.clear();
      descriptionController.clear();
      durationController.clear();

      setState(() {});
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(
            content: Text(
              e.toString(),
              style: GoogleFonts.inter(color: Colors.white),
            ),
            backgroundColor: Colors.red.shade700,
          ));
    }

    setState(() => loading = false);
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: Text(
          "Smart Care Plan",
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF7C3AED), Color(0xFF6D28D9)],
            ),
          ),
        ),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: SizedBox(
            width: 750,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 20,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // -------- HEADER --------
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF7C3AED), Color(0xFF6D28D9)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.3),
                                width: 2,
                              ),
                            ),
                            child: const Icon(
                              Icons.workspace_premium_rounded,
                              color: Colors.white,
                              size: 40,
                            ),
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Smart Care Plan",
                                  style: GoogleFonts.inter(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  "Create subscription plans for your patients",
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    color: Colors.white.withOpacity(0.9),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 32),

                    // -------- AMOUNT --------
                    TextField(
                      controller: amountController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: "Monthly Amount (₹)",
                        prefixIcon: Container(
                          margin: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF7C3AED).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.currency_rupee_rounded,
                            color: Color(0xFF7C3AED),
                            size: 20,
                          ),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF7C3AED), width: 2),
                        ),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                      ),
                    ),

                    const SizedBox(height: 24),

                    // -------- DURATION SECTION --------
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: durationController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: "Plan Duration",
                              prefixIcon: Container(
                                margin: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF7C3AED).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.access_time_rounded,
                                  color: Color(0xFF7C3AED),
                                  size: 20,
                                ),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: Colors.grey.shade300),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: Colors.grey.shade300),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Color(0xFF7C3AED), width: 2),
                              ),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: selectedDurationType,
                                isExpanded: true,
                                icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF7C3AED)),
                                items: const [
                                  DropdownMenuItem(
                                    value: "minutes",
                                    child: Text("Minutes", style: TextStyle(fontWeight: FontWeight.w600)),
                                  ),
                                  DropdownMenuItem(
                                    value: "hours",
                                    child: Text("Hours", style: TextStyle(fontWeight: FontWeight.w600)),
                                  ),
                                  DropdownMenuItem(
                                    value: "days",
                                    child: Text("Days", style: TextStyle(fontWeight: FontWeight.w600)),
                                  ),
                                ],
                                onChanged: (value) {
                                  setState(() {
                                    selectedDurationType = value!;
                                  });
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    const SizedBox(height: 24),

                    // -------- DESCRIPTION --------
                    TextField(
                      controller: descriptionController,
                      maxLines: 4,
                      decoration: InputDecoration(
                        labelText: "Plan Description",
                        hintText: "Describe what this care plan includes...",
                        prefixIcon: Container(
                          margin: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF7C3AED).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.description_rounded,
                            color: Color(0xFF7C3AED),
                            size: 20,
                          ),
                        ),
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF7C3AED), width: 2),
                        ),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                      ),
                    ),

                    const SizedBox(height: 32),

                    // -------- SUBMIT BUTTON --------
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: loading ? null : savePlan,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF7C3AED),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (loading)
                              const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            else
                              const Icon(Icons.check_circle_outline_rounded),
                            const SizedBox(width: 10),
                            Text(
                              loading ? "Creating Plan..." : "Create Care Plan",
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    amountController.dispose();
    descriptionController.dispose();
    durationController.dispose();
    super.dispose();
  }
}
