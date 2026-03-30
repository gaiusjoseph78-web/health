# 🔧 Smart Care Plan - Not Working Fix

## 🚨 Problem Description

The Smart Care Plan free consultation feature is not working even though the code appears correct.

---

## ✅ Root Cause Identified

**Missing Firestore Composite Index**

The query in `book_appointment_page.dart` uses **THREE where clauses**:
```dart
.collection('smartcareplans')
.where('patientId', isEqualTo: widget.patientId)      // Condition 1
.where('status', isEqualTo: 'active')                 // Condition 2
.where('expiresAt', isGreaterThan: Timestamp.now())   // Condition 3
.limit(1)
```

Firestore requires a **composite index** when querying with multiple where clauses on different fields.

---

## 🔧 Solution Applied

### 1. **Added Firestore Index** ✅

**File**: `firestore.indexes.json`

**Added:**
```json
{
  "collectionGroup": "smartcareplans",
  "queryScope": "COLLECTION",
  "fields": [
    {
      "fieldPath": "patientId",
      "order": "ASCENDING"
    },
    {
      "fieldPath": "status",
      "order": "ASCENDING"
    },
    {
      "fieldPath": "expiresAt",
      "order": "ASCENDING"
    }
  ]
}
```

---

## 📋 Deployment Steps

### Step 1: Deploy Index to Firebase

Run this command in your terminal:

```bash
cd health_connect
firebase deploy --only firestore:indexes
```

Or manually:
1. Open [Firebase Console](https://console.firebase.google.com/)
2. Navigate to **Firestore Database**
3. Click **Indexes** tab
4. Click **Add Index**
5. Enter the index configuration above

### Step 2: Wait for Index Creation

- Index creation may take **5-10 minutes**
- You'll see status change from "Building" → "Enabled"
- Don't delete the old index if it exists

### Step 3: Test the Feature

1. Open the app
2. Login as a patient with an active Smart Care Plan
3. Try to book an appointment
4. Check console logs for:
   ```
   ✅ SmartCare Plan Check: ACTIVE - FREE APPOINTMENT
   📅 Plan expires at: 2026-12-31 23:59:59.000
   ```

---

## 🧪 Testing Checklist

### Test Case 1: Active Smart Plan (Should be FREE)
- [ ] Patient has active plan with future expiration
- [ ] Book appointment
- [ ] See "FREE" in consultation fee card
- [ ] No Razorpay payment opened
- [ ] Appointment saved with `isPaid: true`, `paymentMethod: 'SmartCare Plan'`

### Test Case 2: Expired Plan (Should require payment)
- [ ] Patient has expired plan
- [ ] Book appointment
- [ ] See consultation fee amount (₹X)
- [ ] Razorpay payment opens
- [ ] Payment required to complete booking

### Test Case 3: No Plan (Should require payment)
- [ ] Patient has no plan
- [ ] Book appointment
- [ ] See consultation fee amount (₹X)
- [ ] Razorpay payment opens
- [ ] Payment required to complete booking

---

## 🐛 Common Issues & Solutions

### Issue 1: "Error checking SmartCare plan" in console

**Symptom:**
```
❌ Error checking SmartCare plan: FirebaseException: The query requires an index
```

**Solution:**
- Deploy the index as shown above
- Wait for index to be created (check Firebase Console)

---

### Issue 2: Plan always shows as NOT ACTIVE

**Symptom:**
```
✅ SmartCare Plan Check: NOT ACTIVE - PAYMENT REQUIRED
```

Even though you have an active plan in Firestore.

**Possible Causes:**

1. **Wrong Collection Name**
   - Check Firestore: Should be `smartcareplans` (not `smart_care_plans` or `plans`)
   
2. **Wrong Field Names**
   - Verify these exact field names:
     - `patientId` (case-sensitive)
     - `status` (not `planStatus`)
     - `expiresAt` (not `expiryDate` or `endDate`)

3. **Wrong Data Types**
   - `patientId`: String
   - `status`: String ('active', not boolean)
   - `expiresAt`: Timestamp (not String or DateTime)

4. **Plan Actually Expired**
   - Check `expiresAt` field value
   - Must be in the future
   - Example: `Timestamp(2026-12-31)` ✅
   - Example: `Timestamp(2025-01-01)` ❌ (already expired)

---

### Issue 3: Console shows ACTIVE but still asks for payment

**Symptom:**
```
✅ SmartCare Plan Check: ACTIVE - FREE APPOINTMENT
```
But Razorpay still opens.

**Possible Cause:**
- Race condition: Booking before plan check completes
- Check `_isLoadingPlanCheck` state

**Solution:**
Verify the booking flow checks the plan status:

```dart
// In _bookAppointment() method
if (_hasActiveSmartPlan) {
  // Save directly - FREE
  appointmentData['isPaid'] = true;
  appointmentData['paymentMethod'] = 'SmartCare Plan';
  appointmentData['amountPaid'] = 0;
  await FirebaseFirestore.instance.collection('appointments').add(appointmentData);
} else {
  // Proceed to payment
  _pendingAppointmentData = appointmentData;
  _openRazorpayPayment();
}
```

---

### Issue 4: Works in debug mode but not in release

**Possible Cause:**
- Different Firebase project configurations
- Missing indexes in production

**Solution:**
- Deploy indexes to all environments (dev, staging, prod)
- Check `firebase_options.dart` for correct project IDs

---

## 🔍 Debugging Steps

### Step 1: Check Firestore Data

Open Firebase Console → Firestore Database:

```javascript
smartcareplans/{planId}
{
  patientId: "patient_123",        // ✅ Must match logged-in patient
  status: "active",                // ✅ Must be 'active' (lowercase)
  expiresAt: Timestamp(2026-12-31), // ✅ Must be future date
  activatedAt: Timestamp(...),
  planType: "Yearly",
  amount: 999
}
```

### Step 2: Check Console Logs

Enable verbose logging and look for:

```
✅ SmartCare Plan Check: ACTIVE - FREE APPOINTMENT
📅 Plan expires at: 2026-12-31 23:59:59.000
```

OR

```
✅ SmartCare Plan Check: NOT ACTIVE - PAYMENT REQUIRED
```

### Step 3: Check State Variables

Add debug breakpoints or print statements:

```dart
print('DEBUG: _hasActiveSmartPlan = $_hasActiveSmartPlan');
print('DEBUG: _isLoadingPlanCheck = $_isLoadingPlanCheck');
```

### Step 4: Check Query Execution

Temporarily add more detailed logging:

```dart
Future<void> _checkSmartPlanStatus() async {
  try {
    setState(() => _isLoadingPlanCheck = true);
    
    print('🔍 Querying smartcareplans collection...');
    print('🔍 patientId: ${widget.patientId}');
    
    final planSnapshot = await FirebaseFirestore.instance
        .collection('smartcareplans')
        .where('patientId', isEqualTo: widget.patientId)
        .where('status', isEqualTo: 'active')
        .where('expiresAt', isGreaterThan: Timestamp.now())
        .limit(1)
        .get();
    
    print('📊 Query returned ${planSnapshot.docs.length} documents');
    
    if (planSnapshot.docs.isNotEmpty) {
      final planData = planSnapshot.docs.first.data();
      print('📄 Plan data: $planData');
      print('📅 expiresAt: ${(planData['expiresAt'] as Timestamp).toDate()}');
    }
    
    if (mounted) {
      setState(() {
        _hasActiveSmartPlan = planSnapshot.docs.isNotEmpty;
        _isLoadingPlanCheck = false;
      });
      
      print('✅ SmartCare Plan Check: ${_hasActiveSmartPlan ? "ACTIVE - FREE APPOINTMENT" : "NOT ACTIVE - PAYMENT REQUIRED"}');
    }
  } catch (e) {
    print('❌ Error checking SmartCare plan: $e');
    if (mounted) setState(() => _isLoadingPlanCheck = false);
  }
}
```

---

## 📊 Firestore Security Rules

Make sure your Firestore rules allow reading smart care plans:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    
    // Allow patients to read their own smart care plans
    match /smartcareplans/{planId} {
      allow read: if request.auth != null && 
                     resource.data.patientId == request.auth.uid;
      
      // Only allow creation via server/admin
      allow create: if false;
      allow update, delete: if false;
    }
    
    // ... other rules
  }
}
```

---

## 🎯 Verification After Fix

### Expected Behavior:

#### With Active Smart Plan:
1. ✅ Opens book appointment page
2. ✅ Selects hospital and doctor
3. ✅ Chooses date and time slot
4. ✅ Fills appointment details
5. ✅ Taps "Confirm Appointment"
6. ✅ Shows green "FREE" badge
7. ✅ Saves appointment directly (no payment)
8. ✅ Console shows: "ACTIVE - FREE APPOINTMENT"
9. ✅ Appointment saved with:
   - `isPaid: true`
   - `paymentMethod: "SmartCare Plan"`
   - `amountPaid: 0`

#### Without Active Plan:
1. ✅ Opens book appointment page
2. ✅ Selects hospital and doctor
3. ✅ Chooses date and time slot
4. ✅ Fills appointment details
5. ✅ Taps "Confirm Appointment"
6. ✅ Shows blue fee amount (₹X)
7. ✅ Opens Razorpay payment gateway
8. ✅ Patient pays via UPI/Card/Wallet
9. ✅ Console shows: "NOT ACTIVE - PAYMENT REQUIRED"
10. ✅ Appointment saved with:
    - `isPaid: true`
    - `paymentMethod: "Razorpay"`
    - `paymentId: "pay_xyz..."`
    - `amountPaid: 500`

---

## 📞 Still Not Working?

If you've tried everything and it's still not working:

### Collect This Information:

1. **Console Logs:**
   - Full error messages
   - SmartCare Plan check output
   
2. **Firestore Data:**
   - Screenshot of smartcareplans document
   - Field names and values
   
3. **Index Status:**
   - Firebase Console → Firestore → Indexes
   - Screenshot of smartcareplans index status
   
4. **Code Version:**
   - Confirm `book_appointment_page.dart` has the updated code
   - Line 220-250 (plan check logic)
   - Line 360-375 (booking logic)

### Then:
- Double-check all field names are exact matches (case-sensitive)
- Verify the index is created and enabled in Firebase Console
- Ensure Firestore rules allow reading
- Test with a known active plan (future expiration date)

---

## 📝 Summary

**Problem:** Missing Firestore composite index  
**Solution:** Add index to `firestore.indexes.json` and deploy  
**Time to Fix:** 10-15 minutes (including index creation time)

**Files Modified:**
- ✅ `firestore.indexes.json` - Added composite index
- ✅ `book_appointment_page.dart` - Enhanced validation (already done)

**Next Steps:**
1. Deploy index: `firebase deploy --only firestore:indexes`
2. Wait for index creation (5-10 minutes)
3. Test with active Smart Care Plan
4. Verify FREE consultation booking works

---

**Version**: 1.0  
**Created**: March 28, 2026  
**Purpose**: Troubleshooting guide for Smart Care Plan feature
