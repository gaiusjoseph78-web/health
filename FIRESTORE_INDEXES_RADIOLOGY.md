# Firestore Indexes for Radiology Booking System 📊

## Required Composite Indexes

### 1. **Radiology Appointments - Hospital Assignment Page**

#### Index 1: Unassigned Pending Bookings
```
Collection: radiology_appointments
Fields:
  - status (Ascending)
  - createdAt (Descending)
```
**Used by**: `_buildUnassignedBookingsList()` in `hospital_radiology_assignment_page.dart`
**Query**:
```dart
FirebaseFirestore.instance
  .collection('radiology_appointments')
  .where('status', isEqualTo: 'pending')
  .orderBy('createdAt', descending: true)
```

---

#### Index 2: All Bookings by Status
```
Collection: radiology_appointments
Fields:
  - status (Ascending)
  - createdAt (Descending)
```
**Used by**: Filter functionality (pending, confirmed, completed, cancelled)
**Query**:
```dart
FirebaseFirestore.instance
  .collection('radiology_appointments')
  .where('status', isEqualTo: filterStatus)
  .orderBy('createdAt', descending: true)
```

---

### 2. **Hospital Radiology Bookings Page**

#### Index 3: Hospital-Specific Bookings
```
Collection: radiology_appointments
Fields:
  - hospitalId (Ascending)
  - createdAt (Descending)
```
**Used by**: `_buildAssignedBookingsStream()` in `hospital_radiology_bookings_page.dart`
**Query**:
```dart
FirebaseFirestore.instance
  .collection('radiology_appointments')
  .where('hospitalId', isEqualTo: hospitalId)
  .orderBy('createdAt', descending: true)
```

---

#### Index 4: Hospital Bookings with Status Filter
```
Collection: radiology_appointments
Fields:
  - hospitalId (Ascending)
  - status (Ascending)
  - createdAt (Descending)
```
**Used by**: Status filtering in hospital bookings page
**Query**:
```dart
FirebaseFirestore.instance
  .collection('radiology_appointments')
  .where('hospitalId', isEqualTo: hospitalId)
  .where('status', isEqualTo: status)
  .orderBy('createdAt', descending: true)
```

---

### 3. **Patient Booking Creation**

#### Index 5: Date-Based Queries (Future Feature)
```
Collection: radiology_appointments
Fields:
  - date (Ascending)
  - status (Ascending)
```
**Used by**: Future features like "Today's appointments"
**Query**:
```dart
FirebaseFirestore.instance
  .collection('radiology_appointments')
  .where('date', isEqualTo: todayDate)
  .where('status', isEqualTo: 'confirmed')
```

---

## Single-Field Indexes (Auto-Created)

These are automatically created by Firestore and don't need manual setup:

✅ `status` (Ascending/Descending)
✅ `createdAt` (Ascending/Descending)
✅ `hospitalId` (Ascending/Descending)
✅ `patientId` (Ascending/Descending)
✅ `date` (Ascending/Descending)
✅ `appointmentType` (Ascending/Descending)

---

## How to Create These Indexes

### Method 1: Firebase Console (Recommended for Testing)

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select your project
3. Navigate to **Firestore Database** → **Indexes** tab
4. Click **"Create Index"**
5. Fill in:
   - **Collection ID**: `radiology_appointments`
   - **Fields to index**: Add fields in order
   - **Query scope**: Collection

Example for Index 4:
```
Collection ID: radiology_appointments
Fields:
  1. hospitalId (Ascending)
  2. status (Ascending)
  3. createdAt (Descending)
Query scope: Collection
```

---

### Method 2: Firestore Indexes JSON File (Recommended for Production)

Create a file `firestore.indexes.json`:

```json
{
  "indexes": [
    {
      "collectionGroup": "radiology_appointments",
      "queryScope": "COLLECTION",
      "fields": [
        {
          "fieldPath": "status",
          "order": "ASCENDING"
        },
        {
          "fieldPath": "createdAt",
          "order": "DESCENDING"
        }
      ]
    },
    {
      "collectionGroup": "radiology_appointments",
      "queryScope": "COLLECTION",
      "fields": [
        {
          "fieldPath": "hospitalId",
          "order": "ASCENDING"
        },
        {
          "fieldPath": "createdAt",
          "order": "DESCENDING"
        }
      ]
    },
    {
      "collectionGroup": "radiology_appointments",
      "queryScope": "COLLECTION",
      "fields": [
        {
          "fieldPath": "hospitalId",
          "order": "ASCENDING"
        },
        {
          "fieldPath": "status",
          "order": "ASCENDING"
        },
        {
          "fieldPath": "createdAt",
          "order": "DESCENDING"
        }
      ]
    },
    {
      "collectionGroup": "radiology_appointments",
      "queryScope": "COLLECTION",
      "fields": [
        {
          "fieldPath": "date",
          "order": "ASCENDING"
        },
        {
          "fieldPath": "status",
          "order": "ASCENDING"
        }
      ]
    }
  ],
  "fieldOverrides": []
}
```

Then deploy using Firebase CLI:
```bash
firebase deploy --only firestore:indexes
```

---

## Field Overrides (Optional)

For array queries (hospitals with available scans):

```json
{
  "fieldOverrides": [
    {
      "collectionGroup": "hospitals",
      "fieldPath": "availableScans",
      "ttl": false,
      "indexes": [
        {
          "order": "ASCENDING",
          "queryScope": "COLLECTION"
        },
        {
          "order": "DESCENDING",
          "queryScope": "COLLECTION"
        },
        {
          "arrayConfig": "CONTAINS",
          "queryScope": "COLLECTION"
        }
      ]
    }
  ]
}
```

---

## Complete firestore.rules File

Update your `firestore.rules` for security:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    
    // Helper function to check if user is authenticated
    function isAuthenticated() {
      return request.auth != null;
    }
    
    // Helper function to check if user is a patient
    function isPatient() {
      return isAuthenticated() && 
             exists(/databases/$(database)/documents/patients/$(request.auth.uid));
    }
    
    // Helper function to check if user is hospital staff
    function isHospital() {
      return isAuthenticated() && 
             exists(/databases/$(database)/documents/hospitals/$(request.auth.uid));
    }
    
    // Patients collection
    match /patients/{patientId} {
      allow read: if isAuthenticated();
      allow write: if isPatient() && request.auth.uid == patientId;
    }
    
    // Hospitals collection
    match /hospitals/{hospitalId} {
      allow read: if isAuthenticated();
      allow write: if isHospital() && request.auth.uid == hospitalId;
    }
    
    // Radiology Appointments collection
    match /radiology_appointments/{appointmentId} {
      // Allow read access based on role
      allow read: if isAuthenticated() && (
        // Patient can read their own appointments
        resource.data.patientId == request.auth.uid ||
        // Hospital can read appointments assigned to them
        (resource.data.hospitalId == request.auth.uid) ||
        // Admin/super user can read all (optional)
        get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role == 'admin'
      );
      
      // Patients can create new radiology appointments
      allow create: if isPatient() && 
                       request.auth.uid == request.resource.data.patientId &&
                       request.resource.data.keys().hasAll(['patientId', 'scanType', 'bodyPart', 'date', 'time']);
      
      // Patients can update their own appointments (with restrictions)
      allow update: if isPatient() && 
                       resource.data.patientId == request.auth.uid &&
                       request.resource.data.diff(resource.data).affectedKeys().hasOnly(['notes', 'selectedDate', 'selectedTime']);
      
      // Hospitals can update assigned appointments
      allow update: if isHospital() && 
                       resource.data.hospitalId == request.auth.uid &&
                       request.resource.data.diff(resource.data).affectedKeys().hasOnly(['status', 'hospitalId', 'hospitalName', 'assignedAt', 'updatedAt']);
      
      // Only admins or system can delete
      allow delete: if false; // Prevent deletion for safety
    }
    
    // Doctors collection
    match /doctors/{doctorId} {
      allow read: if isAuthenticated();
      allow write: if isHospital();
    }
    
    // Medical Records collection
    match /medical_records/{recordId} {
      allow read: if isAuthenticated();
      allow write: if isHospital() || isPatient();
    }
  }
}
```

---

## Verification Steps

After creating indexes:

### 1. Check Index Status
```bash
# Using Firebase CLI
firebase firestore:indexes
```

### 2. Test Each Query

**Test 1: Unassigned Bookings**
```dart
// Should work without errors
final snapshot = await FirebaseFirestore.instance
    .collection('radiology_appointments')
    .where('status', isEqualTo: 'pending')
    .orderBy('createdAt', descending: true)
    .get();
```

**Test 2: Hospital Bookings**
```dart
final snapshot = await FirebaseFirestore.instance
    .collection('radiology_appointments')
    .where('hospitalId', isEqualTo: hospitalId)
    .orderBy('createdAt', descending: true)
    .get();
```

**Test 3: Combined Query**
```dart
final snapshot = await FirebaseFirestore.instance
    .collection('radiology_appointments')
    .where('hospitalId', isEqualTo: hospitalId)
    .where('status', isEqualTo: 'pending')
    .orderBy('createdAt', descending: true)
    .get();
```

---

## Common Errors & Solutions

### Error 1: "The query requires an index"
**Solution**: Create the composite index as specified above

### Error 2: "Error creating index: Already exists"
**Solution**: Index already exists, no action needed

### Error 3: "Index not yet built"
**Solution**: Wait for index to finish building (can take a few minutes for large datasets)

---

## Monitoring & Optimization

### Check Index Usage
1. Go to Firebase Console
2. **Firestore Database** → **Indexes** tab
3. Review "Reads" column to see usage statistics

### Optimize Costs
- Delete unused indexes
- Use single-field indexes when possible
- Limit result sets with `.limit()`

### Example Cost-Saving Query
```dart
// Instead of fetching all pending bookings
final all = await query.get(); // ❌ Expensive

// Fetch only first 20
final some = await query.limit(20).get(); // ✅ Cost-effective
```

---

## Quick Setup Checklist

- [ ] Create Index 1: status + createdAt
- [ ] Create Index 2: hospitalId + createdAt  
- [ ] Create Index 3: hospitalId + status + createdAt
- [ ] Create Index 4: date + status (for future features)
- [ ] Update firestore.rules with radiology permissions
- [ ] Deploy rules: `firebase deploy --only firestore:rules`
- [ ] Deploy indexes: `firebase deploy --only firestore:indexes`
- [ ] Test all queries in app
- [ ] Monitor index usage in Firebase Console

---

## Estimated Build Time

| Index Complexity | Build Time |
|------------------|------------|
| Simple (2 fields) | 1-5 minutes |
| Medium (3 fields) | 5-15 minutes |
| Complex (4+ fields) | 15-30 minutes |

**Note**: Build time depends on existing data volume. New collections build instantly.

---

**Status**: ⚠️ **Action Required** - Create these indexes before deploying to production  
**Priority**: High - Queries will fail without proper indexes  
**Impact**: All radiology booking features depend on these indexes
