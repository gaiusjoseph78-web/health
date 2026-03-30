# 🔧 Debugging Smart Care Plans Not Showing

## 📊 Debug Logging Added

I've added comprehensive debug logging to help identify why plans aren't showing. When you open the Smart Care Plans page, check the console for these logs:

---

## 🔍 Console Output to Look For

### Level 1: Query Results
```
📊 SmartCare Plans Debug:
  - Has data: true/false
  - Total docs: X
```

**What it means:**
- `Has data: false` → Firestore query returned nothing (check index or data)
- `Total docs: 0` → No matching plans in database
- `Total docs: X` → X plans found in Firestore

---

### Level 2: Individual Plan Details
```
  Plan 0: ID=abc123, patientId=patient_456, status=active, expiresAt=Timestamp(2027-03-28)
  Plan 1: ID=def456, patientId=null, status=active, expiresAt=Timestamp(2027-03-28)
```

**What to check:**
- `patientId=patient_XXX` → This is an activated plan for specific patient
- `patientId=null` or `TEMPLATE` → This is an available template
- `status=active` → Plan is active (good!)
- `status=expired` → Plan expired (filtered out by query)
- `expiresAt=Timestamp(future date)` → Not expired yet (good!)
- `expiresAt=Timestamp(past date)` → Expired (won't show)

---

### Level 3: Filtering Logic
```
    - Checking abc123: patientId match? true (myId=patient_456, docPatientId=patient_456)
    - Template? def456: true
  ✅ My activated plans: 1
  🛒 Available templates: 1
  📋 Total plans to show: 2
```

**What to check:**
- `patientId match? true` → Plan belongs to current patient
- `Template? true` → Plan is available for purchase
- If all show `patientId match? false` → Wrong patient ID being used
- If all show `Template? false` → No templates available

---

### Level 4: Rendering Details
```
📄 Rendering plan abc123:
   - amount: 999
   - description: Yearly coverage
   - expiresAt: Timestamp(2027-03-28)
   - patientId: patient_456
   - doctors field exists: false
   - Doctors count: 0
```

**What to check:**
- All required fields present (amount, description, expiresAt)
- `doctors field exists` → Whether doctors array was saved
- `Doctors count` → Number of doctors (0 is OK if not required)

---

## 🐛 Common Issues & Solutions

### Issue 1: "Has data: false" or "Total docs: 0"

**Possible Causes:**
1. No plans created in Firestore yet
2. Firestore index not deployed
3. Query filters too restrictive
4. Wrong collection name

**Solutions:**

#### Check Firebase Console:
1. Go to **Firestore Database**
2. Look for `patient_plans` collection
3. Verify documents exist with:
   ```javascript
   // Template example:
   {
     createdByHospitalId: "hospital_xyz",
     amount: 999,
     description: "Yearly Plan",
     expiresAt: Timestamp(2027-03-28),  // Must be in future
     status: "active"
   }
   ```

#### Deploy Firestore Index:
```bash
cd health_connect
firebase deploy --only firestore:indexes
```

Wait 5-10 minutes for index to build.

---

### Issue 2: "Total docs: X" but "My activated plans: 0" and "Available templates: 0"

**Possible Cause:** All plans are either:
- Expired (`expiresAt` in the past)
- Inactive (`status != 'active'`)

**Solution:**
Check plan data in Firebase Console:
```javascript
{
  status: "active",      // ✅ Must be exactly this
  expiresAt: Timestamp(2027-03-28)  // ✅ Must be in future
}
```

If expired, create new plan with future expiration date.

---

### Issue 3: "My activated plans: 0" (But you purchased a plan)

**Possible Causes:**
1. `_patientId` not fetched correctly
2. Activated plan has wrong `patientId`
3. Patient ID mismatch (case sensitivity)

**Debug Steps:**

#### Step 1: Check Patient ID Fetching
Look for this log early in app startup:
```
✅ Patient ID fetched: patient_456
```

If missing or null, check:
- User is logged in (Firebase Auth)
- `patient_users` collection has document for this user
- Document has `patientId` field

#### Step 2: Check Activated Plan Data
In Firebase Console, find your activated plan:
```javascript
{
  patientId: "patient_456",  // ✅ Must match logged-in user
  planId: "template_123",
  status: "active",
  expiresAt: Timestamp(2027-03-28)
}
```

If `patientId` is missing or wrong, re-activate the plan.

---

### Issue 4: "Available templates: 0" (But admin created plans)

**Possible Causes:**
1. Templates have `patientId` field (they shouldn't!)
2. Templates are expired
3. Templates marked as inactive

**Solution:**

Check template in Firebase Console:
```javascript
{
  // ✅ Should NOT have patientId field
  createdByHospitalId: "hospital_xyz",
  amount: 999,
  status: "active",
  expiresAt: Timestamp(2027-03-28)
}
```

If it has `patientId`, delete that field using Firebase Console.

---

### Issue 5: Plans show but crash on rendering

**Error**: "NoSuchMethodError: The method '[]' was called on null"

**Cause**: Missing required fields in plan document

**Solution:**

The code now handles missing fields defensively:
```dart
final List doctors = (data['doctors'] is List) ? data['doctors'] : [];
```

But you should still ensure plans have these fields:
- `amount` (number)
- `description` (string)
- `expiresAt` (timestamp)
- `status` (string: "active")

Optional fields (code handles if missing):
- `doctors` (array)
- `patientId` (only for activated plans)

---

## 🧪 Test Scenarios

### Test 1: Fresh Install (No Plans)

**Expected Console:**
```
📊 SmartCare Plans Debug:
  - Has data: true
  - Total docs: 0
  ⚠️ No plans to display!
```

**Expected UI**: Empty state message

---

### Test 2: Admin Creates Template

After admin creates plan in their dashboard:

**Expected Console:**
```
📊 SmartCare Plans Debug:
  - Has data: true
  - Total docs: 1
  Plan 0: ID=abc123, patientId=TEMPLATE, status=active
    - Template? abc123: true
  ✅ My activated plans: 0
  🛒 Available templates: 1
  📋 Total plans to show: 1
```

**Expected UI**: Plan card with "Subscribe" button

---

### Test 3: After Purchase

After successfully paying for a plan:

**Expected Console:**
```
📊 SmartCare Plans Debug:
  - Has data: true
  - Total docs: 2
  Plan 0: ID=activated_xyz, patientId=patient_456, status=active
    - Checking activated_xyz: patientId match? true
  Plan 1: ID=template_abc, patientId=TEMPLATE, status=active
    - Template? template_abc: true
  ✅ My activated plans: 1
  🛒 Available templates: 1
  📋 Total plans to show: 2
```

**Expected UI**: 
1. First card: "ACTIVE PLAN" badge (purple)
2. Second card: "Subscribe" button

---

## 🔧 Manual Fixes

### Fix 1: Add Missing Fields to Existing Plan

In Firebase Console, edit plan document:

**For Templates:**
```javascript
{
  // Add if missing:
  "status": "active",
  "expiresAt": {"timestamp": "2027-03-28T00:00:00Z"},
  "amount": 999,
  "description": "Yearly health coverage"
}
```

**For Activated Plans:**
```javascript
{
  // Add if missing:
  "patientId": "patient_456",
  "status": "active",
  "expiresAt": {"timestamp": "2027-03-28T00:00:00Z"}
}
```

---

### Fix 2: Remove Incorrect patientId from Template

If template incorrectly has `patientId`:

1. Go to Firebase Console → Firestore → patient_plans
2. Find template document
3. Click on document
4. Delete the `patientId` field
5. Save

---

### Fix 3: Update Expired Plans

For plans with past expiration:

1. Go to Firebase Console → Firestore → patient_plans
2. Find expired plan
3. Update `expiresAt` to future date:
   ```
   expiresAt = DateTime.now().add(Duration(days: 365))
   ```
4. Or change `status` to "inactive"

---

## 📞 Still Not Working?

### Collect This Info:

1. **Full Console Logs** - Copy all debug output
2. **Firebase Screenshot** - Show patient_plans collection documents
3. **Index Status** - Screenshot of Firestore indexes page
4. **User Info** - Are you logged in as patient? Which patient ID?

### Then Check:

- [ ] Firestore index is enabled (not "Building")
- [ ] At least one plan exists in `patient_plans`
- [ ] Plan has `status: "active"`
- [ ] Plan has `expiresAt` in future
- [ ] Template does NOT have `patientId` field
- [ ] Activated plan HAS `patientId` field
- [ ] You're logged in as a patient (not admin/hospital)

---

## ✅ Expected Successful Flow

```
1. App loads → Fetch patient ID
   ✅ Patient ID: patient_456

2. Query Firestore → Get all active plans
   ✅ Found 3 plans

3. Filter client-side:
   - Plan A: patientId=patient_456 → My activated plan
   - Plan B: no patientId → Available template  
   - Plan C: patientId=other_patient → Filtered out

4. Display:
   ✅ My activated plans: 1
   ✅ Available templates: 1
   ✅ Total showing: 2 plans

5. User sees:
   - Purple "ACTIVE PLAN" badge (Plan A)
   - Blue "Subscribe" button (Plan B)
```

---

**Version**: 1.0  
**Date**: March 28, 2026  
**Purpose**: Debug Smart Care Plans visibility issues  
**Status**: Debug logging active - check console!
