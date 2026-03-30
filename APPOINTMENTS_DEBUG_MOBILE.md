# My Appointments - Scheduled Appointments Not Showing (Mobile Debug)

## Issue
Scheduled appointments are not displaying in the mobile app's "My Appointments" page.

---

## 🔍 Debugging Steps Added

I've added comprehensive logging to help identify the issue. The logs will show exactly what's happening when the appointments are loaded.

### What the Logs Will Show:

```
Loading appointments for patient: [PATIENT_ID]
Current time: [NOW]
Total documents fetched: [X]

Checking appointment [DOC_ID]:
  - Status: [STATUS]
  - Patient ID: [PATIENT_ID]
  - Found appointmentDate: [DATE]
  - ✅ Adding to list
  
Total valid appointments: [X]
State updated: [X] appointments
```

---

## 📱 How to Debug

### Step 1: Run the App in Debug Mode

```bash
cd health_connect
flutter run
```

### Step 2: Navigate to My Appointments

1. Login as a patient
2. Go to profile/menu
3. Tap "My Appointments"

### Step 3: Check Console Logs

Look for these key outputs:

#### **Scenario A: No Documents Fetched**
```
Loading appointments for patient: patient123
Total documents fetched: 0
```
**Problem**: Firestore query returned no results  
**Possible Causes**:
- No appointments exist for this patient
- Firestore security rules blocking access
- Wrong patient ID

#### **Scenario B: All Filtered Out by Status**
```
Checking appointment abc123:
  - Status: completed  ← NOT "scheduled"
  - Skipping: Status is not "scheduled"
```
**Problem**: Appointments don't have `status: 'scheduled'`  
**Solution**: Check book appointment page saves correct status

#### **Scenario C: All Filtered Out by Date**
```
Checking appointment abc123:
  - Found appointmentDate: 2026-03-25 10:00:00
  - Skipping: Date is in the past
```
**Problem**: Appointment dates are in the past  
**Solution**: Create new appointments with future dates

#### **Scenario D: Missing Date Field**
```
Checking appointment abc123:
  - Status: scheduled
  - Skipping: No date field found
```
**Problem**: Appointment document missing `appointmentDate` field  
**Solution**: Check book appointment page saves date correctly

#### **Scenario E: Working Correctly**
```
Checking appointment abc123:
  - Status: scheduled
  - Found appointmentDate: 2026-03-30 10:00:00
  - ✅ Adding to list

Total valid appointments: 3
State updated: 3 appointments
```
**Status**: Everything working! If still not showing, it's a UI rendering issue

---

## 🛠️ Common Issues & Solutions

### Issue 1: Wrong Status Value
**Symptom**: All appointments skipped due to status

**Check Firestore**:
```
appointments/{docId}
{
  'status': 'scheduled'  ← Must be lowercase 'scheduled'
}
```

**If wrong**, update book_appointment_page.dart line 326:
```dart
'status': 'scheduled',  // Ensure this is correct
```

---

### Issue 2: Missing appointmentDate Field
**Symptom**: "No date field found"

**Check Firestore**:
```
appointments/{docId}
{
  'appointmentDate': Timestamp(2026-03-30 10:00:00)  ← Must exist
}
```

**Verify in book_appointment_page.dart** line 324:
```dart
'appointmentDate': Timestamp.fromDate(_selectedDate!),
```

---

### Issue 3: Past Dates Filtered
**Symptom**: All appointments filtered as "past"

**The code filters out past appointments**:
```dart
if (appointmentDate.isBefore(now)) continue;
```

**Solution**: Book appointments with future dates or check timezone issues

---

### Issue 4: Firestore Index Required
**Symptom**: Error in console about composite index

**Error Message**:
```
The query requires an index
```

**Solution**: 
1. Click the link in error message
2. Create the required index
3. Wait 5-10 minutes for index to build

**Index Configuration**:
```
Collection: appointments
Fields:
  - patientId (Ascending)
  - createdAt (Descending)
```

---

### Issue 5: Firestore Security Rules
**Symptom**: Permission denied error

**Check Firestore Rules**:
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /appointments/{appointmentId} {
      // Allow patients to read their own appointments
      allow read: if request.auth != null && 
                     resource.data.patientId == request.auth.uid;
      allow write: if request.auth != null;
    }
  }
}
```

---

### Issue 6: Patient ID Mismatch
**Symptom**: "Total documents fetched: 0"

**Check**:
1. Verify patient ID is correct
2. In Firebase Console → appointments collection
3. Check if `patientId` field matches logged-in user

**Debug**: Add this to book_appointment_page.dart:
```dart
print('Booking with patientId: ${widget.patientId}');
```

---

## 🧪 Test Appointment Creation

### Create a Test Appointment Manually

1. Open Firebase Console
2. Go to Firestore Database
3. Navigate to `appointments` collection
4. Add document with these fields:

```javascript
{
  'patientId': '[YOUR_TEST_PATIENT_ID]',  // ← Replace with actual ID
  'doctorId': 'test_doctor',
  'doctorName': 'Dr. Test',
  'hospitalId': 'test_hospital',
  'hospitalName': 'Test Hospital',
  'appointmentDate': Timestamp(future_date),  // ← MUST be future
  'appointmentTime': '10:00 AM - 11:00 AM',
  'status': 'scheduled',  // ← MUST be 'scheduled'
  'createdAt': Timestamp.now(),
  'notes': 'Test appointment',
  'consultationFee': 500,
  'isPaid': true,
  'paymentMethod': 'Test'
}
```

5. Refresh My Appointments page
6. Check if it appears

---

## 📊 Expected Data Structure

### Firestore Document:
```javascript
// appointments/{appointmentId}
{
  "patientId": "patient123",           // Required for query
  "doctorId": "doctor456",
  "doctorName": "Dr. John Smith",
  "hospitalId": "hospital789",
  "hospitalName": "City Hospital",
  "appointmentDate": Timestamp(2026-03-30 10:00:00),  // Required, must be future
  "appointmentTime": "10:00 AM - 11:00 AM",
  "status": "scheduled",               // Required, must be 'scheduled'
  "createdAt": Timestamp(2026-03-27),  // Required for ordering
  "notes": "Regular checkup",
  "consultationFee": 500,
  "isPaid": true,
  "paymentMethod": "Razorpay",
  "paymentId": "pay_xyz123"
}
```

---

## 🔍 Query Explanation

### The Query Being Executed:
```dart
FirebaseFirestore.instance
  .collection('appointments')
  .where('patientId', isEqualTo: widget.patientId)  // Filter by patient
  .orderBy('createdAt', descending: true)            // Order by creation
  .get();
```

### Then Filtered in Code:
```dart
// 1. Status must be 'scheduled'
if (status != 'scheduled') continue;

// 2. Must have a date field
if (no date field) continue;

// 3. Date must be in future
if (date.isBefore(now)) continue;
```

---

## 🎯 Quick Checklist

Run through this checklist:

- [ ] Patient is logged in
- [ ] Appointments exist in Firestore
- [ ] `patientId` field matches logged-in user
- [ ] `status` field = `'scheduled'` (lowercase)
- [ ] `appointmentDate` field exists and is future date
- [ ] Firestore security rules allow read access
- [ ] Required Firestore index exists
- [ ] No errors in console/logs

---

## 🐛 Known Edge Cases

### 1. Timezone Issues
**Problem**: Appointment shows as "past" even though date is tomorrow

**Cause**: Timezone mismatch between server and client

**Solution**: Use UTC or ensure consistent timezone handling

### 2. Timestamp vs DateTime
**Problem**: Type casting errors

**Ensure**:
```dart
// Firestore stores as Timestamp
'appointmentDate': Timestamp.fromDate(date)

// Read as Timestamp then convert
final date = (data['appointmentDate'] as Timestamp).toDate();
```

### 3. Null Safety
**Problem**: Null pointer exceptions

**Ensure all fields are saved**:
```dart
'appointmentDate': Timestamp.fromDate(_selectedDate!), // ! ensures not null
```

---

## 📝 Next Steps

### After Running with Debug Logs:

1. **Run the app** and navigate to My Appointments
2. **Copy the console output**
3. **Look for patterns**:
   - Are any documents fetched?
   - Why are they being filtered?
   - What's the specific error?

4. **Share the logs** for further troubleshooting

---

## 🚀 Expected Output (Working Scenario)

```
Loading appointments for patient: abc123xyz
Current time: 2026-03-27 14:30:00.000
Total documents fetched: 2

Checking appointment apt001:
  - Status: scheduled
  - Patient ID: abc123xyz
  - Found appointmentDate: 2026-03-30 10:00:00
  - ✅ Adding to list

Checking appointment apt002:
  - Status: scheduled
  - Patient ID: abc123xyz
  - Found appointmentDate: 2026-04-01 15:00:00
  - ✅ Adding to list

Total valid appointments: 2
State updated: 2 appointments
```

UI then displays:
- 2 appointment cards
- Sorted by date (soonest first)
- With full details and payment info

---

## 📞 Need More Help?

If after checking logs you still can't identify the issue:

1. **Share the console logs** from running the app
2. **Share a screenshot** of Firestore document structure
3. **Share any error messages** from console
4. **Confirm**: Can you book new appointments successfully?

---

**Debug Implementation Date**: March 27, 2026  
**File Modified**: `lib/patient/my_appointments_page.dart`  
**Lines Added**: ~25 lines of debug logging  
**Purpose**: Identify why scheduled appointments aren't showing
