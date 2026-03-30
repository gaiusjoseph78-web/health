# Troubleshooting: Scheduled Appointments Not Showing

## 🚨 **IMMEDIATE ACTION REQUIRED**

I've enhanced the debugging significantly. **Run the app now** and check the console output. You should see detailed logs like this:

```
Loading appointments for patient: [YOUR_PATIENT_ID]
Total documents fetched: X

Checking appointment abc123:
  - Status (raw): scheduled
  - Status (processed): "scheduled"
  - Found appointmentDate: 2026-03-30 10:00:00
  - ✅ VALID: Status=scheduled, Date=appointmentDate

Total valid appointments: X
```

---

## 🔍 **Step-by-Step Diagnosis**

### **Step 1: Check Console Output**

Run the app and look for these scenarios:

#### **Scenario A: "Total documents fetched: 0"**
**Problem**: Query returned nothing from Firestore

**Possible Causes:**
1. ❌ No appointments exist for this patient ID
2. ❌ Firestore security rules blocking access
3. ❌ Wrong patient ID being used

**Quick Fix:**
```dart
// Add this debug line before the query:
final currentUid = FirebaseAuth.instance.currentUser?.uid;
print('Current user UID: $currentUid');
print('Patient ID in widget: ${widget.patientId}');
```

---

#### **Scenario B: "Status is 'XYZ' (not 'scheduled')"**
**Problem**: Appointment status doesn't match

**Check Firebase Console → appointments collection:**
```javascript
{
  "status": "Scheduled"  // ❌ Wrong (capital S)
  "status": "SCHEDULED"  // ❌ Wrong (uppercase)
  "status": "scheduled"  // ✅ Correct (lowercase)
}
```

**Solution:**
Manually update the status field in Firebase Console to lowercase `'scheduled'`

---

#### **Scenario C: "No date field found"**
**Problem**: Missing `appointmentDate` field

**Check what fields exist:**
The log will show: `Available fields: patientId, doctorId, status, ...`

**Solution:**
If `appointmentDate` is missing, the booking didn't save properly. Re-book the appointment.

---

#### **Scenario D: "Date is in the past"**
**Problem**: Appointment date already passed

**Example:**
```
❌ Skipping: Date is in the past (2026-03-25 10:00:00)
```

**Solution:**
Book appointments with future dates

---

#### **Scenario E: "✅ VALID" but still not showing**
**Problem**: UI rendering issue

**If you see:**
```
✅ VALID: Status=scheduled, Date=appointmentDate
Total valid appointments: 3
State updated: Showing 3 appointments
```

But UI shows nothing → **It's a widget/UI problem**, not data problem

---

## 🧪 **Manual Test: Create Appointment in Firebase Console**

### **Create a test appointment RIGHT NOW:**

1. Open **Firebase Console** → Firestore Database
2. Go to `appointments` collection
3. Click **"Add Document"**
4. Set these EXACT fields:

| Field | Type | Value |
|-------|------|-------|
| `patientId` | string | `[COPY YOUR PATIENT ID]` |
| `doctorId` | string | `test_doctor` |
| `doctorName` | string | `Dr. Test` |
| `hospitalId` | string | `test_hospital` |
| `hospitalName` | string | `Test Hospital` |
| `appointmentDate` | timestamp | **Pick FUTURE date** (e.g., tomorrow 10 AM) |
| `appointmentTime` | string | `10:00 AM - 11:00 AM` |
| `status` | string | `scheduled` **(lowercase!)** |
| `createdAt` | timestamp | `Now` |
| `notes` | string | `Test appointment` |
| `consultationFee` | number | `500` |

5. **Save** the document
6. **Refresh** My Appointments page in app
7. **Check console logs**

**Expected Result:**
```
Checking appointment [NEW_DOC_ID]:
  - Status (raw): scheduled
  - ✅ VALID: Status=scheduled, Date=appointmentDate
Total valid appointments: 1
```

---

## 🔑 **Critical Checks**

### **1. Patient ID Match**

**In your app, add this debug:**
```dart
@override
void initState() {
  super.initState();
  print('PATIENT ID: ${widget.patientId}');
  
  final currentUser = FirebaseAuth.instance.currentUser;
  print('FIREBASE USER: ${currentUser?.uid}');
  print('MATCH: ${widget.patientId == currentUser?.uid}');
}
```

**They MUST match!**

---

### **2. Status Field Case-Sensitive**

**Firestore document MUST have:**
```javascript
{
  "status": "scheduled"  // lowercase only!
}
```

**NOT:**
```javascript
{
  "status": "Scheduled"  // ❌
  "status": "SCHEDULED"  // ❌
  "status": "confirmed"  // ❌ different status
}
```

---

### **3. Date Field Must Exist**

**Required field:**
```javascript
{
  "appointmentDate": Timestamp(2026-03-30 10:00:00)
}
```

**NOT:**
```javascript
{
  "date": "2026-03-30"  // ❌ wrong field name
  "appointment_date": ... // ❌ underscore instead of camelCase
}
```

---

### **4. Date Must Be Future**

**Code logic:**
```dart
final startOfDay = DateTime(now.year, now.month, now.day);
final appointmentDay = DateTime(appointmentDate.year, ...);

if (appointmentDay.isBefore(startOfDay)) {
  // Will skip!
}
```

**So if appointment is TODAY or FUTURE → Shows**  
**If appointment is YESTERDAY or earlier → Skipped**

---

## 🐛 **Common Issues & Solutions**

### **Issue #1: Documents Exist But Not Showing**

**Console shows:**
```
Total documents fetched: 3
❌ Skipping: Status is "confirmed" (not "scheduled")
❌ Skipping: Status is "completed" (not "scheduled")
❌ Skipping: Status is "cancelled" (not "scheduled")
Total valid appointments: 0
```

**Solution:**
Update the status field in Firebase Console to `'scheduled'`

---

### **Issue #2: Firestore Index Error**

**Error in console:**
```
The query requires an index
```

**Solution:**
1. Click the link in error message
2. Create the index
3. Wait 5-10 minutes

**OR** use the simplified query I just implemented (no `.orderBy`)

---

### **Issue #3: Security Rules Block Access**

**Error:**
```
PERMISSION_DENIED: Missing or insufficient permissions
```

**Fix Firestore Rules:**
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /appointments/{appointmentId} {
      allow read: if request.auth != null && 
                     resource.data.patientId == request.auth.uid;
      allow write: if request.auth != null;
    }
  }
}
```

---

### **Issue #4: Widget Not Refreshing**

**Console shows:**
```
Total valid appointments: 2
State updated: Showing 2 appointments
```

But UI is blank → **Widget state issue**

**Quick Fix:**
Pull down to refresh or restart the page

---

## 📊 **Expected vs Actual Data**

### **What SHOULD Be in Firestore:**

```javascript
// appointments/abc123xyz
{
  "patientId": "patient_123",          // ← Your patient ID
  "doctorId": "doc_456",
  "doctorName": "Dr. John Smith",
  "hospitalId": "hosp_789",
  "hospitalName": "City Hospital",
  "appointmentDate": Timestamp(2026-03-30 10:00:00),  // ← FUTURE date
  "appointmentTime": "10:00 AM - 11:00 AM",
  "status": "scheduled",               // ← MUST be lowercase
  "createdAt": Timestamp(2026-03-27),
  "notes": "Regular checkup",
  "consultationFee": 500,
  "isPaid": true,
  "paymentMethod": "Razorpay"
}
```

### **What the Code Filters For:**

```dart
WHERE patientId == YOUR_PATIENT_ID
AND status == 'scheduled' (lowercase)
AND appointmentDate EXISTS
AND appointmentDate >= TODAY
```

---

## 🎯 **Quick Checklist**

Before asking for help, verify:

- [ ] Run app and check console logs
- [ ] See "Total documents fetched: X" (X > 0)
- [ ] At least one shows "✅ VALID"
- [ ] Status field is lowercase `'scheduled'`
- [ ] `appointmentDate` field exists
- [ ] Date is in the future
- [ ] Patient ID matches logged-in user
- [ ] Created a manual test appointment in Firebase Console
- [ ] Firestore rules allow read access

---

## 📝 **Share These Logs for Help**

If still not working, **copy and paste** the ENTIRE console output:

```
Loading appointments for patient: ...
Current time: ...
Total documents fetched: ...

Checking appointment ...:
  - Status (raw): ...
  - Status (processed): ...
  - Found appointmentDate: ...
  - ✅ VALID or ❌ Skipping...

Total valid appointments: ...
State updated: ...
```

---

## 🚀 **Next Steps**

1. **Run the app** with the new debug code
2. **Copy the console output**
3. **Identify which scenario** matches your case
4. **Apply the solution** from above
5. **If still broken** → Share the full console logs

---

**Debug Enhanced**: March 27, 2026  
**Key Changes**: Removed `.orderBy()` requirement, better logging, clearer filtering  
**File Modified**: `lib/patient/my_appointments_page.dart`
