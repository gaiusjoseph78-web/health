import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:async';

class PatientSmartCarePlanPage extends StatefulWidget {
  const PatientSmartCarePlanPage({super.key});

  @override
  State<PatientSmartCarePlanPage> createState() =>
      _PatientSmartCarePlanPageState();
}

class _PatientSmartCarePlanPageState extends State<PatientSmartCarePlanPage> {
  late Razorpay _razorpay;

  String? pendingPlanId;
  Map<String, dynamic>? pendingPlanData;
  String? _patientId; // Cache patient ID

  // Fetch patient ID from patient_users collection
  Future<void> _fetchPatientId() async {
    try {
      final authUid = FirebaseAuth.instance.currentUser?.uid;
      if (authUid == null) return;

      final patientDoc = await FirebaseFirestore.instance
          .collection('patient_users')
          .doc(authUid)
          .get();

      if (patientDoc.exists && mounted) {
        setState(() {
          _patientId = patientDoc.data()?['patientId'];
        });
      }
    } catch (e) {
      debugPrint("Error fetching patient ID: $e");
    }
  }

  @override
  void initState() {
    super.initState();
    _fetchPatientId(); // Fetch patient ID on init

    _razorpay = Razorpay();

    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  // ==========================================================
  // ================= ACTIVATE PLAN LOGIC ====================
  // ==========================================================

  Future<void> _activatePlan() async {
    if (pendingPlanId == null || pendingPlanData == null) return;

    try {
      final authUid = FirebaseAuth.instance.currentUser!.uid;

      final patientDoc = await FirebaseFirestore.instance
          .collection('patient_users')
          .doc(authUid)
          .get();

      final String patientId = patientDoc['patientId'];

      // Prevent duplicate activation
      final existing = await FirebaseFirestore.instance
          .collection('patient_plans')
          .where('patientId', isEqualTo: patientId)
          .where('planId', isEqualTo: pendingPlanId)
          .get();

      if (existing.docs.isNotEmpty) {
        Fluttertoast.showToast(
          msg: "Plan already activated",
          backgroundColor: Colors.orange,
        );
        return;
      }

      await FirebaseFirestore.instance.collection('patient_plans').add({
        "patientId": patientId,
        "planId": pendingPlanId,
        "hospitalId": pendingPlanData!['createdByHospitalId'],
        "amount": pendingPlanData!['amount'],
        "activatedAt": Timestamp.now(),
        "expiresAt": pendingPlanData!['expiresAt'], // Copy expiration from plan template
        "status": "active",
      });

      Fluttertoast.showToast(
        msg: "Payment Successful! Plan is now active.",
        backgroundColor: Colors.green,
        textColor: Colors.white,
      );

      setState(() {
        pendingPlanId = null;
        pendingPlanData = null;
      });
    } catch (e) {
      debugPrint("Activation Error: $e");
    }
  }

  // ==========================================================
  // ================= PAYMENT HANDLERS =======================
  // ==========================================================

  void _handlePaymentSuccess(PaymentSuccessResponse response) async {
    await _activatePlan();
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    Fluttertoast.showToast(
      msg: "Payment Failed: ${response.message}",
      backgroundColor: Colors.red,
    );
  }

  void _handleExternalWallet(ExternalWalletResponse response) async {
    // This handles GPay/Paytm if selected via external apps
    await _activatePlan();
  }

  // ==========================================================
  // ================= OPEN CHECKOUT (WITH NEW ID) ============
  // ==========================================================

  void _openCheckout(String planId, Map<String, dynamic> data) {
    pendingPlanId = planId;
    pendingPlanData = data;

    // Convert amount to paisa (1 INR = 100 Paisa)
    num rawAmount = data['amount'] ?? 0;
    int amountInPaisa = (rawAmount * 100).toInt();

    var options = {
      'key': 'rzp_test_SULfbNdHWVOWaa', // Your Updated Razorpay Key
      'amount': amountInPaisa,
      'name': 'Health Connect',
      'description': 'SmartCarePlan Subscription',
      'retry': {'enabled': true, 'max_count': 1},
      'prefill': {
        'contact': '9999999999', 
        'email': 'patient@healthconnect.com'
      },
      'external': {
        'wallets': ['paytm', 'gpay'] // Enables Google Pay & Paytm
      }
    };

    try {
      _razorpay.open(options);
    } catch (e) {
      debugPrint("Razorpay Opening Error: ${e.toString()}");
    }
  }

  // ==========================================================
  // ================= UI DESIGN ==============================
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
     appBar: AppBar(
        // Moving the title to the leading side by setting centerTitle to false
        title: const Text(
          "SmartCare Plans", 
          style: TextStyle(
            color: Colors.black87, 
            fontWeight: FontWeight.bold
          )
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false, // This ensures the title stays at the leading edge
        automaticallyImplyLeading: true, // Keeps the back button if navigating from another page
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('patient_plans')
            .where('status', isEqualTo: 'active')
            .where('expiresAt', isGreaterThan: Timestamp.now()) // Filter expired plans
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          // DEBUG: Log what we're getting
          print('📊 SmartCare Plans Debug:');
          print('  - Has data: ${snapshot.hasData}');
          print('  - Total docs: ${snapshot.data?.docs.length ?? 0}');
          
          final allPlans = snapshot.data?.docs ?? [];
          
          // DEBUG: Log each plan
          for (var i = 0; i < allPlans.length; i++) {
            final doc = allPlans[i];
            final data = doc.data() as Map<String, dynamic>;
            print('  Plan $i: ID=${doc.id}, patientId=${data['patientId'] ?? 'TEMPLATE'}, status=${data['status']}, expiresAt=${data['expiresAt']}');
          }
          
          // Separate into activated plans and available templates
          final myActivatedPlans = allPlans.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final hasMatch = data['patientId'] == _patientId;
            print('    - Checking ${doc.id}: patientId match? $hasMatch (myId=$_patientId, docPatientId=${data['patientId']})');
            return hasMatch;
          }).toList();
          
          final availableTemplates = allPlans.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final isTemplate = !data.containsKey('patientId');
            print('    - Template? ${doc.id}: $isTemplate');
            return isTemplate;
          }).toList();
          
          print('  ✅ My activated plans: ${myActivatedPlans.length}');
          print('  🛒 Available templates: ${availableTemplates.length}');
          
          // Combine: Show activated plans first, then available templates
          final plansToShow = myActivatedPlans + availableTemplates;

          print('  📋 Total plans to show: ${plansToShow.length}');
          
          if (plansToShow.isEmpty) {
            print('  ⚠️ No plans to display!');
            return _buildEmptyState();
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: plansToShow.length,
            itemBuilder: (context, index) {
              final doc = plansToShow[index];
              final data = doc.data() as Map<String, dynamic>;
              
              // DEBUG: Log plan data
              print('📄 Rendering plan ${doc.id}:');
              print('   - amount: ${data['amount']}');
              print('   - description: ${data['description']}');
              print('   - expiresAt: ${data['expiresAt']}');
              print('   - patientId: ${data['patientId'] ?? "TEMPLATE"}');
              print('   - doctors field exists: ${data.containsKey('doctors')}');
              
              final List doctors = (data['doctors'] is List) ? data['doctors'] : [];
              print('   - Doctors count: ${doctors.length}');

              return Card(
                elevation: 2,
                margin: const EdgeInsets.only(bottom: 20),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("PREMIUM PLAN", style: TextStyle(color: Color(0xFF7C3AED), fontWeight: FontWeight.w800, fontSize: 12, letterSpacing: 1.2)),
                          // Countdown Timer with callback
                          CountdownTimer(
                            expiryDate: (data['expiresAt'] as Timestamp).toDate(),
                            onExpired: () {
                              setState(() {}); // Refresh UI when plan expires
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text("₹ ${data['amount']}", style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                      const Text("per month", style: TextStyle(color: Colors.grey)),
                      const Divider(height: 32),
                      Text(data['description'] ?? "Comprehensive health coverage for your family.", style: const TextStyle(color: Colors.black54, height: 1.5)),
                      const SizedBox(height: 20),
                      const Text("Included Doctors:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 10),
                      ...doctors.map((doc) => _buildDoctorRow(doc['name'], doc['department'])),
                      const SizedBox(height: 24),
                      // Conditional Button based on expiration
                      _buildActionButton(doc.id, data),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildDoctorRow(String name, String dept) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          const Icon(Icons.verified_user_rounded, size: 16, color: Color(0xFF7C3AED)),
          const SizedBox(width: 10),
          Text("$name • ", style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          Text(dept, style: const TextStyle(color: Colors.grey, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _buildActionButton(String planId, Map<String, dynamic> data) {
    // Check if this is an activated plan or a template
    final hasPatientId = data.containsKey('patientId');
    final expiryDate = (data['expiresAt'] as Timestamp).toDate();
    final isExpired = DateTime.now().isAfter(expiryDate);

    if (hasPatientId) {
      // This is MY activated plan - show status
      if (isExpired) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              "EXPIRED",
              style: TextStyle(
                color: Colors.grey.shade600,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        );
      } else {
        // Active plan - show "Active" badge
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [const Color(0xFF7C3AED), const Color(0xFF8B5CF6)],
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              const Text(
                "ACTIVE PLAN",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        );
      }
    } else {
      // This is a template - show purchase button
      if (isExpired) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              "UNAVAILABLE",
              style: TextStyle(
                color: Colors.grey.shade600,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        );
      } else {
        // Available template - show activate button
        return ElevatedButton(
          onPressed: () => _openCheckout(planId, data),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF7C3AED),
            minimumSize: const Size(double.infinity, 54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text(
            "Subscribe",
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        );
      }
    }
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.layers_clear_outlined, size: 80, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          const Text("No Plans Available", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
        ],
      ),
    );
  }
}

// ==========================================================
// ============== COUNTDOWN TIMER WIDGET ====================
// ==========================================================

class CountdownTimer extends StatefulWidget {
  final DateTime expiryDate;
  final VoidCallback onExpired; // Callback when plan expires
  
  const CountdownTimer({
    super.key,
    required this.expiryDate,
    required this.onExpired,
  });

  @override
  State<CountdownTimer> createState() => _CountdownTimerState();
}

class _CountdownTimerState extends State<CountdownTimer> {
  late Timer _timer;
  Duration _duration = const Duration();

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final now = DateTime.now();
      if (widget.expiryDate.isBefore(now)) {
        _timer.cancel();
        widget.onExpired(); // Trigger parent widget to rebuild
        setState(() => _duration = Duration.zero);
      } else {
        setState(() => _duration = widget.expiryDate.difference(now));
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_duration.isNegative || _duration == Duration.zero) {
      return const Text("Expired", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold));
    }

    String days = _duration.inDays.toString().padLeft(2, '0');
    String hours = (_duration.inHours % 24).toString().padLeft(2, '0');
    String minutes = (_duration.inMinutes % 60).toString().padLeft(2, '0');
    String seconds = (_duration.inSeconds % 60).toString().padLeft(2, '0');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_outlined, size: 14, color: Colors.orange.shade800),
          const SizedBox(width: 6),
          Text(
            "$days d : ${hours}h : ${minutes}m : ${seconds}s",
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.orange.shade900,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}