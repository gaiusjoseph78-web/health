# Firebase Firestore Indexes Configuration Guide

## 📋 Quick Setup

### Method 1: Using Firebase CLI (Recommended)

1. **Install Firebase CLI** (if not already installed):
```bash
npm install -g firebase-tools
```

2. **Login to Firebase**:
```bash
firebase login
```

3. **Navigate to project directory**:
```bash
cd "e:\Health Connect\health_connect"
```

4. **Deploy indexes**:
```bash
firebase deploy --only firestore:indexes
```

---

### Method 2: Manual Creation via Firebase Console

If you prefer to create indexes manually through the Firebase Console, here are all the required indexes:

## 🔵 Doctors Collection Indexes

### Index 1: Hospital Doctors (Alphabetical)
**Used by:** Manage Doctors Page
```
Collection: doctors
Fields:
  - hospitalId (Ascending)
  - name (Ascending)
```

### Index 2: Hospital Doctors by Status
**Used by:** Manage Doctors Page with status filtering
```
Collection: doctors
Fields:
  - hospitalId (Ascending)
  - status (Ascending)
  - name (Ascending)
```

### Index 3: Hospital Doctors by Date
**Used by:** Manage Doctors Page (newest first)
```
Collection: doctors
Fields:
  - hospitalId (Ascending)
  - createdAt (Descending)
```

---

## 📅 Appointments Collection Indexes

### Index 4: Patient Appointments
**Used by:** Medical Records Page, Patient Dashboard
```
Collection: appointments
Fields:
  - patientId (Ascending)
  - createdAt (Descending)
```

### Index 5: Doctor Schedule
**Used by:** Doctor appointment scheduling
```
Collection: appointments
Fields:
  - doctorId (Ascending)
  - date (Ascending)
  - status (Ascending)
```

### Index 6: Hospital Appointments
**Used by:** Hospital Appointments Page
```
Collection: appointments
Fields:
  - hospitalId (Ascending)
  - createdAt (Descending)
```

---

## 🏥 Radiology Appointments Indexes

### Index 7: Patient Radiology History
**Used by:** Medical Records Page (Scan Reports tab)
```
Collection: radiology_appointments
Fields:
  - patientId (Ascending)
  - createdAt (Descending)
```

### Index 8: Radiology by Status
**Used by:** Radiology management pages
```
Collection: radiology_appointments
Fields:
  - status (Ascending)
  - createdAt (Descending)
```

### Index 9: Hospital Radiology Bookings
**Used by:** Hospital Radiology Bookings Page
```
Collection: radiology_appointments
Fields:
  - hospitalId (Ascending)
  - createdAt (Descending)
```

---

## 🩺 Treatments Collection Indexes

### Index 10: Patient Treatments
**Used by:** Medical Records Page (Diagnosis & Treatment Plans)
```
Collection: treatments
Fields:
  - patientId (Ascending)
  - createdAt (Descending)
```

---

## 👥 Patient Users Collection Indexes

### Index 11: Patient Authentication Link
**Used by:** Patient authentication and profile pages
```
Collection: patient_users
Fields:
  - patientId (Ascending)
  - authUid (Ascending)
```

---

## 📊 Admin Patients Collection Indexes

### Index 12: Admin Patient Records
**Used by:** Admin Panel - All Patients Tab
```
Collection: admin_patients
Fields:
  - patientId (Ascending)
  - createdAt (Descending)
```

---

## 🏨 Hospitals Collection Indexes

### Index 13: Hospitals by Available Scans
**Used by:** Radiology booking page
```
Collection: hospitals
Fields:
  - availableScans (Array Contains)
  - status (Ascending)
```

---

## 🔐 Accounts Collection Indexes

### Index 14: Active Hospitals
**Used by:** Patient registration, hospital selection
```
Collection: accounts
Fields:
  - role (Ascending)
  - status (Ascending)
  - hospitalName (Ascending)
```

### Index 15: Hospitals with Scan Services
**Used by:** Radiology booking with hospital filtering
```
Collection: accounts
Fields:
  - role (Ascending)
  - availableScans (Array Contains)
  - status (Ascending)
```

---

## ⚡ Creating Indexes via Firebase Console

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select your project
3. Navigate to **Firestore Database** → **Indexes** tab
4. Click **"Add Index"** or **"Create Index"**
5. Enter the collection ID and fields as shown above
6. Set the order (Ascending/Descending) for each field
7. Click **"Save"**

**Note:** Index creation may take 5-30 minutes depending on data volume.

---

## 🔍 Checking Index Status

You can check the status of your indexes in:
- Firebase Console → Firestore Database → Indexes Tab
- Look for status: **"Enabled"** (ready) vs **"Creating"** (in progress)

---

## 📝 Notes

- **Existing Indexes**: Some basic indexes may already exist from previous usage
- **Build Time**: New indexes typically build within 5-15 minutes for small datasets
- **Query Failures**: Without proper indexes, queries will fail with error messages linking directly to index creation
- **Cost**: Indexes don't cost extra but do use storage space

---

## 🎯 Priority Indexes (Create These First)

If you want to create indexes incrementally, start with these critical ones:

1. ✅ **Index 1** - Doctors by hospital (Manage Doctors page)
2. ✅ **Index 4** - Patient appointments (Medical records)
3. ✅ **Index 7** - Patient radiology (Scan reports)
4. ✅ **Index 10** - Patient treatments (Medical records)
5. ✅ **Index 14** - Active hospitals (Patient registration)

---

## 🛠️ Troubleshooting

### Error: "The query requires an index"
Firebase will provide a direct link to create the missing index. Click the link or manually create the index as specified above.

### Index Build Taking Too Long
- Check if you have large amounts of data
- Indexes build faster on empty collections
- Consider creating indexes before importing bulk data

### Can't Find Index in Console
- Make sure you're looking at the correct Firebase project
- Check that you have sufficient permissions (Owner or Editor role)

---

**Status**: ✅ Complete index configuration for all features  
**Total Indexes**: 15 composite indexes  
**Collections Covered**: 8 collections
