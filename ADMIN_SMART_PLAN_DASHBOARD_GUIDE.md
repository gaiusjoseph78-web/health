# Admin Smart Plan Dashboard - Analytics & Performance Tracking

## Overview
The Admin Smart Plan Dashboard provides comprehensive analytics on SmartCare plan performance, including revenue tracking, subscriber counts, and real-time activity monitoring.

## File Location
`lib/admin/admin_smart_plan_dashboard.dart`

## Features

### 1. 📊 Analytics Overview Cards

**Total Revenue Card** 💰
- Displays cumulative revenue from all plan activations
- Calculated in real-time from `patient_plans` collection
- Format: ₹X,XXX (rounded to nearest rupee)
- Green theme with wallet icon

**Active Users Card** 👥
- Shows total number of plan activations
- Count of all documents in `patient_plans` collection
- Blue theme with people icon
- Updates instantly with new activations

### 2. 📈 Plan Performance Breakdown

Displays each plan with:
- **Plan Description** (truncated if >40 chars)
- **Plan Amount** (₹XXX)
- **Subscriber Count** (number of activations)
- **Market Share** (% of total subscribers)
- Visual card layout with borders

**Example Display:**
```
┌─────────────────────────────────────┐
│ Comprehensive Health Coverage       │
│ ₹999 • 5 subscribers                │
│                          62.5%      │
│                          of total   │
└─────────────────────────────────────┘
```

### 3. 💳 Recent Payments List

Shows last 10 activations with:
- **Patient Name** (fetched from `patient_users`)
- **Activation Date/Time** (formatted: DD MMM YYYY, HH:MM AM/PM)
- **Amount Paid** (green, bold)
- **Payment Status** ("Paid" label)
- Purple payment icon avatar

**Example Entry:**
```
┌─────────────────────────────────────┐
│ 💳 John Doe                         │
│    22 Mar 2026, 02:30 PM            │
│                          ₹999       │
│                          Paid       │
└─────────────────────────────────────┘
```

## Technical Implementation

### Data Sources

**Collections Used:**
1. `patient_plans` - Activation records with amount, patientId, planId
2. `smartcareplans` - Plan details (description, amount)
3. `patient_users` - Patient names for display

**Query Structure:**
```dart
// Main stream for activations
FirebaseFirestore.instance
  .collection('patient_plans')
  .orderBy('activatedAt', descending: true)
  .snapshots()

// Secondary stream for plan details
FirebaseFirestore.instance
  .collection('smartcareplans')
  .snapshots()

// Tertiary fetch for patient names
FirebaseFirestore.instance
  .collection('patient_users')
  .doc(patientId)
  .get()
```

### Real-time Updates

Uses `StreamBuilder` throughout:
- **Revenue Card** - Updates when `patient_plans` changes
- **Subscriber Count** - Updates when `patient_plans` changes
- **Plan Performance** - Updates when either collection changes
- **Recent Payments** - Updates when `patient_plans` changes

### Calculations

#### Total Revenue:
```dart
double totalRevenue = 0;
for (var doc in snapshot.data!.docs) {
  totalRevenue += (doc['amount'] ?? 0).toDouble();
}
```

#### Plan Subscribers:
```dart
Map<String, int> planSubscribers = {};
for (var activation in activations) {
  final planId = activation['planId'] as String?;
  if (planId != null) {
    planSubscribers[planId] = (planSubscribers[planId] ?? 0) + 1;
  }
}
```

#### Market Share Percentage:
```dart
final totalSubscribers = planSubscribers.values.fold(0, (sum, count) => sum + count);
final percentage = totalSubscribers > 0 
    ? (subscriberCount / totalSubscribers * 100) 
    : 0.0;
```

### UI Components

#### Stat Card Widget:
```dart
Widget _buildStatCard(String title, String value, IconData icon, Color color)
```
- Reusable component
- Icon with color theme
- Title (grey, small)
- Value (bold, large)
- White background with shadow

#### Plan Performance List:
Nested StreamBuilders:
1. Outer: Fetches all smartcare plans
2. Inner: Fetches all patient plan activations
3. Calculates metrics and displays

#### Recent Payments:
FutureBuilder inside ListTile:
- Fetches patient name asynchronously
- Shows "Loading..." then actual name
- Formats date with `intl` package

## Dependencies

Required packages (check `pubspec.yaml`):
```yaml
dependencies:
  flutter:
    sdk: flutter
  cloud_firestore: ^X.X.X
  google_fonts: ^X.X.X
  intl: ^0.20.2  # For date formatting
```

## Integration Steps

### 1. Add to Admin Navigation

If you have an admin dashboard/sidebar, add menu item:

```dart
{
  'title': 'Plan Analytics',
  'icon': Icons.analytics_outlined,
  'active': Icons.analytics,
  'page': AdminSmartPlanDashboard(),
}
```

### 2. Access Directly

Navigate from any admin page:
```dart
Navigator.push(
  context,
  MaterialPageRoute(
    builder: (_) => const AdminSmartPlanDashboard(),
  ),
);
```

## User Flow

### Hospital Admin Experience:

1. **Opens Admin Panel**
   - Clicks "Plan Analytics" in sidebar

2. **Sees Overview**
   - Total Revenue: ₹4,995
   - Active Users: 5

3. **Reviews Plan Performance**
   - Plan A: ₹999 • 3 subscribers (60%)
   - Plan B: ₹499 • 2 subscribers (40%)

4. **Checks Recent Activity**
   - "John Doe - ₹999 - 22 Mar 2026, 02:30 PM"
   - "Jane Smith - ₹499 - 22 Mar 2026, 11:15 AM"

5. **Real-time Updates**
   - New activation arrives
   - Revenue updates: ₹4,995 → ₹5,994
   - Subscriber count: 5 → 6
   - New entry appears in recent payments

## Empty States

### No Activations Yet:
```
┌─────────────────────────────┐
│      📊 Analytics Icon      │
│                             │
│   No Plans Activated Yet    │
│  Activations will appear    │
│          here               │
└─────────────────────────────┘
```

### No Plans Created:
```
┌─────────────────────────────┐
│   Plan Performance          │
│                             │
│   No plans created yet      │
└─────────────────────────────┘
```

## Performance Considerations

### Optimization Strategies:

1. **Limited Recent Payments**
   - Only shows last 10 entries
   - Prevents list from getting too long
   ```dart
   itemCount: snapshot.data!.docs.length > 10 
       ? 10 
       : snapshot.data!.docs.length
   ```

2. **Truncated Plan Names**
   - Cuts off at 40 characters
   - Prevents UI overflow
   ```dart
   planName.length > 40 
       ? '${planName.substring(0, 40)}...' 
       : planName
   ```

3. **Efficient Calculations**
   - Single pass through data for revenue
   - Map-based counting for subscribers
   - Percentage calculated on-demand

### Firestore Index Requirements

**Required Index:**
- Collection: `patient_plans`
- Field: `activatedAt` (Descending)

If you see an index error:
1. Run the app
2. Check debug console for Firebase Console link
3. Click link to create index automatically
4. Wait 5-10 minutes for index to build

## Example Scenarios

### Scenario 1: First Activation
**Before:**
- Total Revenue: ₹0
- Active Users: 0
- Recent Payments: Empty

**After Patient Buys ₹999 Plan:**
- Total Revenue: ₹999
- Active Users: 1
- Recent Payments: 1 entry with patient name

### Scenario 2: Multiple Plans
**Hospital Created:**
- Plan A: ₹999 (Premium)
- Plan B: ₹499 (Basic)

**After 5 Activations:**
- Plan A: 3 subscribers (60%)
- Plan B: 2 subscribers (40%)
- Total Revenue: ₹3,995
- Active Users: 5

### Scenario 3: High Volume
**After 50 Activations:**
- Shows top 10 most recent
- Revenue updates in real-time
- Plan percentages adjust dynamically
- All without page refresh!

## Troubleshooting

### Issue: "Index Required" Error
**Solution:** Create composite index via Firebase Console link in debug console

### Issue: Patient Names Show "Loading..."
**Solution:** 
- Check internet connection
- Verify `patient_users` collection exists
- Ensure patientId references are valid

### Issue: Revenue Shows ₹0
**Solution:**
- Check `patient_plans` collection has documents
- Verify `amount` field exists in documents
- Ensure Razorpay payment flow is saving correctly

### Issue: No Recent Payments Shown
**Solution:**
- Verify `activatedAt` timestamp exists in `patient_plans`
- Check Firestore security rules allow read access
- Ensure query ordering is correct

## Future Enhancements (Optional)

### Potential Additions:
1. **Date Range Filter**
   - Last 7 days / 30 days / Custom range
   
2. **Revenue Chart**
   - Line graph showing revenue over time
   
3. **Export Functionality**
   - Download CSV/PDF reports
   
4. **Plan Comparison**
   - Side-by-side feature comparison
   
5. **Growth Metrics**
   - Week-over-week growth percentage
   
6. **Refund Tracking**
   - Net revenue after refunds

## Database Structure Reference

### `patient_plans` Document:
```javascript
{
  "patientId": "patient123",
  "planId": "plan456",
  "hospitalId": "hospital789",
  "amount": 999,
  "activatedAt": Timestamp(2024-01-01 10:00:00),
  "status": "active"
}
```

### `smartcareplans` Document:
```javascript
{
  "description": "Comprehensive health coverage",
  "amount": 999,
  "doctors": [...],
  "expiresAt": Timestamp(...),
  "status": "active",
  "createdByHospitalId": "hospital789"
}
```

### `patient_users` Document:
```javascript
{
  "patientId": "patient123",
  "name": "John Doe",
  "email": "john@example.com",
  // ... other fields
}
```

## Summary

✅ **Real-time Analytics** - Instant updates without refresh  
✅ **Revenue Tracking** - Cumulative total from all activations  
✅ **Performance Metrics** - Per-plan subscriber breakdown  
✅ **Activity Feed** - Last 10 payments with patient names  
✅ **Professional UI** - Clean cards, proper formatting  
✅ **Empty States** - Helpful messages when no data  
✅ **Optimized** - Efficient calculations, limited lists  

The dashboard is production-ready and provides hospital admins with complete visibility into SmartCare plan performance! 🚀📊
