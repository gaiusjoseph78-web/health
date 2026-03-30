# 📱 Appointment Reminder Notifications - Setup Guide

## ✅ What's Been Implemented

Your Health Connect app now sends **push notifications 1 hour before scheduled appointments**!

### Features Added:
1. **Automatic Notification Scheduling** - When booking an appointment
2. **1-Hour Reminder** - Alerts users before their appointment time
3. **Auto-Cancellation** - Removes notifications when appointments are cancelled
4. **Cross-Platform Support** - Works on Android and iOS
5. **Background Execution** - Notifications work even when app is closed

---

## 🚀 Required Setup Steps

### Step 1: Install Dependencies
Run the following command in your project directory:

```bash
cd "e:\Health Connect\health_connect"
flutter pub get
```

This will install:
- `flutter_local_notifications: ^18.0.1`
- `timezone: ^0.10.0`

---

### Step 2: Android Configuration

#### 2.1 Update AndroidManifest.xml
Open: `android/app/src/main/AndroidManifest.xml`

Add these permissions inside the `<manifest>` tag (before `<application>`):

```xml
<!-- Required for notifications -->
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
<uses-permission android:name="android.permission.VIBRATE"/>
<uses-permission android:name="android.permission.USE_FULL_SCREEN_INTENT"/>
<uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
```

#### 2.2 Enable Exact Alarms (Android 12+)
In the same file, add this inside the `<application>` tag:

```xml
<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
    <intent-filter>
        <action android:name="android.intent.action.BOOT_COMPLETED"/>
        <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
        <action android:name="android.intent.action.QUICKBOOT_POWERON" />
        <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
    </intent-filter>
</receiver>
```

#### 2.3 ProGuard Rules (Optional - for release builds)
Create/Edit: `android/app/proguard-rules.pro`

Add:
```proguard
-keep class com.dexterous.** { *; }
```

---

### Step 3: iOS Configuration

#### 3.1 Update Info.plist
Open: `ios/Runner/Info.plist`

Add these keys:

```xml
<key>UIBackgroundModes</key>
<array>
    <string>fetch</string>
    <string>remote-notification</string>
</array>
```

#### 3.2 Enable Push Notifications
1. Open Xcode: `ios/Runner.xcworkspace`
2. Select your project → Runner
3. Go to "Signing & Capabilities"
4. Click "+ Capability"
5. Add "Push Notifications"
6. Add "Background Modes" → Check "Remote notifications"

---

### Step 4: Test the Implementation

#### 4.1 Build and Run
```bash
flutter clean
flutter pub get
flutter run
```

#### 4.2 Grant Permissions (Android 13+)
When you first run the app:
- A permission dialog will appear asking for notification permissions
- Tap "Allow" to receive appointment reminders

#### 4.3 Test Booking an Appointment
1. Book an appointment for at least 1 hour in the future
2. Check console logs - you should see:
   ```
   Notification scheduled for: [datetime]
   ```

#### 4.4 Verify Notification
- Wait until 1 hour before the appointment time
- You should receive a push notification with:
  - **Title**: "Appointment Reminder"
  - **Body**: "You have an appointment with [Doctor Name] in 1 hour at [Hospital]"

---

## 🔧 How It Works

### Notification Flow:
1. **User books appointment** → App schedules notification for 1 hour before
2. **System stores notification** → Uses exact alarm timing
3. **1 hour before appointment** → Notification appears on device
4. **User taps notification** → Can open app directly
5. **Appointment cancelled** → Notification automatically removed

### Code Integration Points:

#### ✅ Patient Booking Pages:
- `lib/patient/book_appointment_page.dart`
- `lib/patient/patient_appointment_page.dart`

#### ✅ Main Initialization:
- `lib/main.dart` - Initializes notification service on app start

#### ✅ Notification Service:
- `lib/core/notification_service.dart` - Handles all notification logic

---

## 📋 Notification Details

### Android:
- **Channel ID**: `appointment_reminders`
- **Channel Name**: `Appointment Reminders`
- **Importance**: High
- **Sound**: Plays notification sound
- **Vibration**: Enabled
- **Badge**: Shows on app icon
- **Priority**: High priority

### iOS:
- **Alert**: Shows banner/alert
- **Badge**: Updates app icon badge
- **Sound**: Plays notification sound
- **Interruption Level**: Time-sensitive

---

## 🎯 Notification Message Format

Example notification:
```
📱 Appointment Reminder
You have an appointment with Dr. John Smith in 1 hour 
at City General Hospital
```

---

## ⚠️ Important Notes

### Android 12+ (API 31+):
- Requires `SCHEDULE_EXACT_ALARM` permission
- User must grant notification permission at runtime
- Notifications work even in Doze mode (battery optimization)

### iOS:
- Requires real device for testing (simulators don't support local notifications well)
- Make sure device date/time is set correctly

### General:
- Notifications only schedule if appointment is >1 hour in future
- If appointment is booked less than 1 hour before, no notification is sent
- Cancelling appointment automatically removes its notification

---

## 🐛 Troubleshooting

### Notifications Not Showing?

**Check:**
1. ✅ Permissions granted (Android 13+)
2. ✅ App not force-closed (iOS background fetch)
3. ✅ Device date/time is correct
4. ✅ Console shows "Notification scheduled for: ..."

**Debug Mode:**
Check Flutter console for these messages:
- `Notification service initialized`
- `Notification scheduled for: [datetime]`
- `Cancelled notification for appointment: [id]`

### Permission Issues?

**Android:**
```bash
adb shell pm grant com.health_connect.android android.permission.POST_NOTIFICATIONS
```

**Reset App Permissions:**
Uninstall and reinstall the app, then grant permissions when prompted.

---

## 📞 Testing Scenarios

### ✅ Scenario 1: Normal Booking
- Book appointment for tomorrow at 3:00 PM
- Expected: Notification today at 2:00 PM

### ✅ Scenario 2: Immediate Cancellation
- Book appointment
- Immediately cancel it
- Expected: Notification should be cancelled, never appears

### ✅ Scenario 3: Short Notice Booking
- Book appointment for 30 minutes from now
- Expected: No notification scheduled (less than 1 hour)

---

## 🎉 Success Indicators

You'll know it's working when:
1. ✅ Console shows initialization message
2. ✅ Permission dialog appears on first launch
3. ✅ Booking confirmation includes notification scheduling log
4. ✅ Notification appears at the scheduled reminder time
5. ✅ Cancelling appointment removes the notification

---

## 📚 Additional Resources

- [flutter_local_notifications Documentation](https://pub.dev/packages/flutter_local_notifications)
- [Android Notification Guide](https://developer.android.com/guide/topics/ui/notifiers/notifications)
- [iOS Local Notification Guide](https://developer.apple.com/documentation/usernotifications)

---

**Need Help?**
Check the console logs for detailed debugging information about notification scheduling and delivery.
