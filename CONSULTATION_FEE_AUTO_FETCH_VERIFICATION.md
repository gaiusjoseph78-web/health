# Consultation Fee Auto-Fetch Implementation ✅

## Overview
The consultation fee is **automatically fetched from the doctor's profile** when a patient selects a doctor in the book appointment page. This ensures accurate, real-time fee display for payment processing.

---

## ✅ Current Implementation Status

**Status**: ✅ **COMPLETE & FUNCTIONAL**

The fee fetching mechanism is already implemented in:
- **File**: `lib/patient/book_appointment_page.dart`
- **Method**: `_fetchConsultationFee()`
- **Trigger**: When doctor is selected from dropdown

---

## 🔧 How It Works

### Data Flow:

```
Patient opens Book Appointment
    ↓
Selects Hospital
    ↓
Selects Doctor from dropdown
    ↓
onChanged() triggered
    ↓
Calls _fetchConsultationFee()
    ↓
Queries Firestore: doctors/{doctorId}
    ↓
Reads 'consultationFee' field
    ↓
Updates state: _consultationFee = value
    ↓
UI updates automatically:
  - Fee card shows amount
  - Razorpay amount set
  - Payment calculation done
```

---

## 📝 Code Implementation

### 1. **Fee Fetching Method** (Line 132-155)

```dart
// Fetch consultation fee for selected doctor
Future<void> _fetchConsultationFee() async {
  if (_selectedDoctorId == null) return;
  
  try {
    setState(() => _isLoadingFee = true);
    
    final doc = await FirebaseFirestore.instance
        .collection('doctors')
        .doc(_selectedDoctorId)
        .get();
    
    if (doc.exists) {
      final data = doc.data() as Map<String, dynamic>;
      setState(() {
        _consultationFee = int.tryParse(data['consultationFee']?.toString() ?? '0') ?? 0;
      });
    }
  } catch (e) {
    print('Error fetching fee: $e');
  } finally {
    if (mounted) setState(() => _isLoadingFee = false);
  }
}
```

**What it does:**
- ✅ Queries Firestore for selected doctor
- ✅ Reads `consultationFee` field from doctor's profile
- ✅ Parses fee to integer safely
- ✅ Updates UI with loading state
- ✅ Error handling included

---

### 2. **Auto-Trigger on Doctor Selection** (Line 544-552)

```dart
onChanged: (val) {
  setState(() { 
    _selectedDoctorId = val; 
    _selectedTimeSlot = null;
    _consultationFee = 0; // Reset fee
  });
  _fetchAvailableSlots();
  _fetchConsultationFee(); // ← Fetch new doctor's fee
},
```

**What happens:**
1. Patient selects a doctor
2. Doctor ID is saved
3. Time slot reset
4. Fee reset to 0 (temporary)
5. **Fee fetching triggered automatically**
6. Available slots fetched

---

### 3. **Fee Display Card** (Line 629-717)

```dart
Widget _buildConsultationFeeCard() {
  if (_selectedDoctorId == null) return const SizedBox.shrink();
  
  return Card(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    color: _hasActiveSmartPlan 
        ? const Color(0xFFDCFCE7) // Green if Smart Plan
        : const Color(0xFFDBEAFE), // Blue if regular
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // ... icon and label ...
              if (_isLoadingFee)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Container(
                  // ... fee badge styling ...
                  child: Text(
                    _hasActiveSmartPlan ? 'FREE' : '₹$_consultationFee',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          // ... payment info text ...
        ],
      ),
    ),
  );
}
```

**Visual behavior:**
- Shows loading spinner while fetching
- Displays actual fee once loaded
- Green "FREE" if Smart Plan active
- Blue "₹X" if regular payment needed

---

### 4. **Razorpay Integration** (Line 158-186)

```dart
void _openRazorpayPayment() {
  if (_consultationFee <= 0) {
    CustomSnackBarUtil.error(context: context, message: "Invalid consultation fee");
    return;
  }
  
  // Convert to paisa (1 INR = 100 Paisa)
  final amountInPaisa = _consultationFee * 100;
  
  var options = {
    'key': 'rzp_test_SULfbNdHWVOWaa',
    'amount': amountInPaisa,  // ← Uses fetched fee
    'name': 'Health Connect',
    'description': 'Doctor Consultation Fee',
    // ... other options
  };
  
  try {
    _razorpay.open(options);
  } catch (e) {
    CustomSnackBarUtil.error(context: context, message: "Payment error: $e");
  }
}
```

**Payment logic:**
- Uses `_consultationFee` from Firestore
- Converts to paisa for Razorpay
- Opens payment gateway with exact amount

---

## 🎯 Complete User Journey

### Step-by-Step Experience:

#### 1. **Patient Opens Book Appointment**
```
┌─────────────────────────────┐
│   Book Appointment          │
├─────────────────────────────┤
│ Select Hospital:            │
│ [City Hospital ▼]           │
│                             │
│ Select Doctor:              │
│ [Choose...]                 │
└─────────────────────────────┘
```

#### 2. **Patient Selects Doctor**
```
┌─────────────────────────────┐
│ Select Doctor:              │
│ [Dr. John Smith ▼]          │ ← Just selected
│                             │
│ ⏳ Loading fee...            │ ← Spinner appears
└─────────────────────────────┘
```

#### 3. **Fee Loads from Firestore**
```
Query: doctors/{doctorId}
Response: {
  'name': 'Dr. John Smith',
  'consultationFee': '500',
  'specialization': 'Cardiology'
}
```

#### 4. **Fee Display Updates**
```
┌─────────────────────────────┐
│ 💰 Consultation Fee  [₹500] │
│                             │
│ Amount payable via Razorpay │
└─────────────────────────────┘
```

#### 5. **Patient Confirms & Pays**
```
Tap "Confirm Appointment"
    ↓
If NO Smart Plan → Razorpay opens
    ↓
Amount: ₹500 (from fetched fee)
    ↓
Patient pays successfully
```

---

## 📊 Firestore Data Structure

### Doctor Document:
```javascript
// Firestore: doctors/{doctorId}
{
  'name': 'Dr. John Smith',
  'email': 'doctor@hospital.com',
  'specialization': 'Cardiology',
  'qualification': 'MBBS, MD',
  'experience': '10',
  'consultationFee': '500',  // ← THIS FIELD IS READ
  'hospitalId': 'hospital123',
  'status': 'active',
  // ... other fields
}
```

**Key Field**: `consultationFee` (String or Number)

---

## 🧪 Testing Scenarios

### Test Case 1: Fee Loads Correctly
1. Open Book Appointment
2. Select hospital
3. Select doctor with ₹500 fee
4. **Verify**: Fee card shows "₹500" after brief load
5. **Verify**: No errors in console

### Test Case 2: Different Doctors, Different Fees
1. Select Dr. Smith (₹500)
2. **Verify**: Shows ₹500
3. Change to Dr. Jones (₹800)
4. **Verify**: Updates to ₹800
5. **Verify**: Fee refreshes automatically

### Test Case 3: Zero Fee Handling
1. Select doctor with ₹0 or null fee
2. **Verify**: Shows "₹0" or handles gracefully
3. **Verify**: No crash on invalid fee

### Test Case 4: Smart Plan + Fee Display
1. Patient has active Smart Plan
2. Select any doctor
3. **Verify**: Shows "FREE" in green
4. **Verify**: Actual fee still fetched but not charged

---

## 🔍 Debugging & Verification

### Console Logs:
```dart
// Add these lines to verify fetching:
print('Fetching fee for doctor: $_selectedDoctorId');
print('Fee fetched: $_consultationFee');
```

### Expected Output:
```
Fetching fee for doctor: abc123xyz
Fee fetched: 500
```

### Common Issues:

| Issue | Cause | Solution |
|-------|-------|----------|
| Fee shows ₹0 | Doctor has no fee field | Edit doctor profile, add fee |
| Fee doesn't update | onChanged not calling fetch | Check line 551 implementation |
| Loading forever | Firestore query fails | Check internet, doctor ID |
| Crash on parse | Invalid fee format | Use `int.tryParse()` (already handled) |

---

## 📋 Checklist: Is It Working?

Run through this checklist:

- [ ] Doctor has `consultationFee` field in Firestore ✅
- [ ] Fee field contains valid number (e.g., "500") ✅
- [ ] Book appointment page opens ✅
- [ ] Select doctor from dropdown ✅
- [ ] Brief loading spinner appears ✅
- [ ] Fee displays correctly (e.g., "₹500") ✅
- [ ] Confirm button opens Razorpay with correct amount ✅
- [ ] No errors in console ✅

---

## 🎯 Key Features

### ✅ **Automatic Fetching**
- No manual refresh needed
- Triggers on doctor selection
- Real-time data from Firestore

### ✅ **Loading State**
- Shows spinner while fetching
- Prevents UI confusion
- Professional user experience

### ✅ **Error Handling**
- Try-catch blocks
- Safe parsing with fallback
- Graceful degradation

### ✅ **Dynamic Updates**
- Changes when doctor changes
- Resets properly
- No stale data

### ✅ **Integration**
- Works with Razorpay
- Smart Plan detection
- Payment calculation

---

## 💡 How to Verify It's Working

### Quick Test:

1. **Open App** → Patient login
2. **Navigate** → Book Appointment
3. **Select** Hospital
4. **Select** Doctor
5. **Watch** Fee card below date/time
6. **See** "₹X" amount appear after selection
7. **Confirm** Razorpay shows same amount

**Expected Result**: Fee matches doctor's profile in Firestore ✅

---

## 🔗 Related Files

### Source of Truth:
- **Firestore**: `doctors/{doctorId}` → `consultationFee` field

### Implementation:
- `lib/patient/book_appointment_page.dart`:
  - Line 132-155: `_fetchConsultationFee()` method
  - Line 544-552: Auto-trigger on doctor change
  - Line 629-717: Fee display card
  - Line 158-186: Razorpay integration

### Management:
- `lib/hospital/add_doctor_page.dart`: Adding fee when creating doctor
- `lib/hospital/edit_doctor_profile_page.dart`: Updating fee

---

## 🎉 Summary

**The consultation fee auto-fetching is ALREADY WORKING!** ✨

When a patient selects a doctor:
1. ✅ System queries Firestore
2. ✅ Reads doctor's `consultationFee` field
3. ✅ Displays fee in real-time
4. ✅ Uses fee for Razorpay payment
5. ✅ Updates dynamically if doctor changes

**No additional implementation needed** - the feature is complete and functional!

---

**Implementation Date**: March 27, 2026 (Already Completed)  
**Status**: ✅ Fully Functional  
**Location**: `lib/patient/book_appointment_page.dart`  
**Auto-Triggers**: On doctor selection  
**Data Source**: Firestore `doctors` collection
