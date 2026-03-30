# SmartCare Plans - Automatic Expiration System

## Overview
The SmartCare Plans system now includes automatic expiration handling that ensures expired plans are automatically filtered out for patients and deactivated in the database.

## Implementation Details

### 1. Patient Side - Automatic Filtering ✅

**File:** `lib/patient/patient_smartcare_plan_page.dart`

**Query Enhancement:**
```dart
StreamBuilder<QuerySnapshot>(
  stream: FirebaseFirestore.instance
      .collection('smartcareplans')
      .where('status', isEqualTo: 'active')
      .where('expiresAt', isGreaterThan: Timestamp.now()) // Filter expired
      .snapshots(),
  // ...
)
```

**How It Works:**
- Only shows plans with `status = 'active'`
- Only shows plans where `expiresAt > current time`
- Expired plans **automatically disappear** from patient view at the exact minute they expire
- No manual intervention needed

### 2. Hospital/Admin Side - Auto-Deactivation ✅

**File:** `lib/admin/smart_care_plan_page.dart`

**Automatic Cleanup Method:**
```dart
Future<void> _deactivateExpiredPlans() async {
  final now = Timestamp.now();
  
  // Find all active plans that have expired
  final expiredSnap = await FirebaseFirestore.instance
      .collection('smartcareplans')
      .where('status', isEqualTo: 'active')
      .where('expiresAt', isLessThan: now)
      .get();

  // Batch update to mark them as 'expired'
  WriteBatch batch = FirebaseFirestore.instance.batch();
  for (var doc in expiredSnap.docs) {
    batch.update(doc.reference, {'status': 'expired'});
  }
  await batch.commit();
}
```

**When It Runs:**
- Automatically called in `initState()` when hospital opens the SmartCare Plan page
- Updates database to formally mark expired plans as `"expired"`
- Shows notification if any plans were auto-deactivated

### 3. How Expiration is Calculated

**During Plan Creation:**
```dart
DateTime now = DateTime.now();
DateTime expiry;

if (selectedDurationType == "minutes") {
  expiry = now.add(Duration(minutes: durationValue));
} else if (selectedDurationType == "hours") {
  expiry = now.add(Duration(hours: durationValue));
} else {
  expiry = now.add(Duration(days: durationValue));
}

// Save to Firestore
await FirebaseFirestore.instance.collection('smartcareplans').add({
  "expiresAt": Timestamp.fromDate(expiry),
  "status": "active",
  // ... other fields
});
```

## Firestore Index Requirement ⚠️

When combining two different fields in a query (`status` AND `expiresAt`), Firestore requires a **Composite Index**.

### How to Create the Index:

1. **Run the app** and navigate to the SmartCare Plans page
2. **Check Debug Console** - You'll see an error like:
   ```
   The query requires an index. You can create it here: 
   https://console.firebase.google.com/v1/r/project/YOUR_PROJECT/firestore/indexes?create_index=...
   ```
3. **Click the link** - It will open Firebase Console
4. **Create the index** - Click "Create" button
5. **Wait 5-10 minutes** for the index to build

### Required Indexes:

**Collection:** `smartcareplans`

| Field | Order |
|-------|-------|
| status | Ascending |
| expiresAt | Ascending |

**OR**

| Field | Order |
|-------|-------|
| status | Ascending |
| expiresAt | Descending |

*(Create both indexes for optimal performance)*

## Example Scenarios

### Scenario 1: 24-Hour Plan
- **Created:** Monday 10:00 AM
- **Duration:** 1 day
- **Expires:** Tuesday 10:00 AM
- **Patient View:** Plan visible until Tuesday 9:59:59 AM, disappears at 10:00:00 AM

### Scenario 2: 6-Hour Flash Sale
- **Created:** 2:00 PM
- **Duration:** 6 hours
- **Expires:** 8:00 PM
- **Patient View:** Automatically hidden at 8:00 PM sharp

### Scenario 3: 30-Minute Quick Offer
- **Created:** 3:00 PM
- **Duration:** 30 minutes
- **Expires:** 3:30 PM
- **Patient View:** Gone at 3:30 PM

## Database Structure

### SmartCare Plan Document:
```javascript
{
  "amount": 999,
  "description": "Comprehensive health coverage",
  "doctors": [
    {"name": "Dr. Smith", "department": "Cardiology"},
    {"name": "Dr. Jones", "department": "Neurology"}
  ],
  "createdByHospitalId": "hospital123",
  "createdAt": Timestamp(2024-01-01 10:00:00),
  "expiresAt": Timestamp(2024-01-02 10:00:00), // 24 hours later
  "status": "active" // or "expired"
}
```

## Benefits

✅ **Automatic Filtering** - Patients never see expired plans  
✅ **Database Cleanliness** - Expired plans are formally marked in DB  
✅ **No Server Costs** - Client-side logic, no Cloud Functions needed  
✅ **Real-time Updates** - Plans disappear instantly when they expire  
✅ **Batch Operations** - Efficient bulk updates using WriteBatch  
✅ **User Feedback** - Hospitals notified when plans auto-deactivate  
✅ **Countdown Timer** - Live countdown showing time remaining creates urgency  
✅ **Professional UI** - Tabular figures prevent number jumping during countdown  

## Countdown Timer Feature ⏱️

The patient view now includes a **live countdown timer** that updates every second!

### Features:
- **Real-time Updates** - Ticks down every second
- **Professional Display** - `DD d : HH h : MM m : SS s`
- **Auto-Cancel** - Stops when plan expires, shows "Expired"
- **Memory Efficient** - Properly disposed when widget removed
- **Visual Design** - Orange theme with timer icon
- **Tabular Figures** - Numbers don't jump (fixed-width digits)
- **Callback System** - Triggers UI refresh when expired
- **Dynamic Button** - Activate button disappears at expiry

### Visual Appearance:
```
┌──────────────────────────────────────┐
│ 🟠 PREMIUM PLAN    ⏱️ 05d:12h:30m:45s │
│                                      │
│ [Activate with Google Pay]           │
└──────────────────────────────────────┘
```

When expired:
```
┌──────────────────────────────────────┐
│ 🟠 PREMIUM PLAN         ❌ EXPIRED   │
│                                      │
│ [PLAN EXPIRED] (disabled grey)       │
└──────────────────────────────────────┘
```  

## Testing

### Test Expiration:
1. Create a plan with **1-minute duration**
2. Observe it appears in patient app
3. Wait 1 minute
4. Plan should disappear from patient view
5. Open hospital admin page - should see deactivation notification
6. Check console logs for auto-deactivation count

### Test Button State Change:
1. Create a plan with **2-minute duration**
2. Patient sees countdown timer + purple "Activate" button
3. Watch timer tick down: `00d:00h:01m:30s` → `00d:00h:00m:05s`
4. At `00d:00h:00m:00s`:
   - Timer shows "Expired"
   - Button instantly changes to grey "PLAN EXPIRED"
   - Button is disabled (cannot click)
5. No page refresh needed - happens in real-time!

### Check Console Logs:
```
📊 Found 1 expired plans
✅ 1 plans automatically deactivated
```

## Troubleshooting

### Issue: Query Error / Index Required
**Solution:** Click the Firebase Console link in debug console to create index

### Issue: Plans Not Disappearing
**Solution:** 
- Check device time is synced
- Verify `expiresAt` field exists in Firestore
- Ensure status is still "active"

### Issue: Index Takes Too Long
**Solution:** Usually takes 5-10 minutes. Check Firebase Console > Firestore > Indexes tab

## Future Enhancements (Optional)

If you need server-side expiration (for critical business logic), consider:
- **Firebase Cloud Functions** with scheduled triggers
- **Firestore TTL policies** (when available)
- **Background job services** like Cloud Scheduler

For now, this client-side solution is cost-effective and works perfectly for the use case!
