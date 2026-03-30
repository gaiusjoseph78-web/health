# 🔔 Notification Troubleshooting Guide

## 📱 How to Test Notifications

### Method 1: Use the Built-in Test Tool (Recommended)

1. **Open your Health Connect app**
2. **Tap the bell icon** (🔔) in the top-right corner of the dashboard
3. **Tap "Send Test Notification"**
4. **Wait 5 seconds** - You should receive a notification!

### Method 2: Book an Appointment

1. Book an appointment for **at least 2 hours in the future**
2. Check console logs for: `Notification scheduled for: [datetime]`
3. Wait until 1 hour before the appointment time
4. You should receive a reminder notification

---

## ❌ Why Notifications Might Not Appear

### Issue 1: Permission Not Granted
**Symptoms:** No notifications appear, no errors shown

**Solution:**
- Go to: **Settings → Apps → Health Connect → Notifications**
- Enable **"Allow notifications"**
- On Android 13+: Grant permission when the app asks

### Issue 2: Do Not Disturb Mode
**Symptoms:** Phone is silent, no notification sounds

**Solution:**
- Swipe down from top of screen
- Turn off **Do Not Disturb** mode
- Or allow notifications in DND settings

### Issue 3: App Force-Closed
**Symptoms:** Notifications work when app is open, but not when closed

**Solution:**
- Don't force-close the app
- Let it run in background
- Some phones kill background apps - check battery optimization settings

### Issue 4: Notification Channel Disabled
**Symptoms:** Never received any notifications

**Solution:**
```
Settings → Apps → Health Connect → Notifications → Appointment Reminders
→ Enable "Show notifications"
```

---

## 🔍 Debug Steps

### Step 1: Check Console Logs
Run your app and watch for these messages:

```
✅ Good signs:
- "Notification service initialized"
- "Android notification permission: true"
- "Notification scheduled for: [datetime]"

❌ Bad signs:
- "Cannot schedule notification in the past"
- "Error scheduling notification: ..."
```

### Step 2: Verify Scheduled Notifications
After booking an appointment, you should see:
```
Notification scheduled for: 2024-03-20 14:30:00.000
```

If you don't see this, the notification wasn't scheduled.

### Step 3: Check Appointment Time
Make sure your appointment is **more than 1 hour in the future**.

Example:
- Current time: 2:00 PM
- Appointment at: 2:30 PM → ❌ No notification (less than 1 hour)
- Appointment at: 4:00 PM → ✅ Notification at 3:00 PM

---

## 🛠️ Common Fixes

### Fix 1: Re-grant Permissions
```
1. Uninstall the app
2. Reinstall
3. Grant notification permission when prompted
```

### Fix 2: Clear App Data
```
Settings → Apps → Health Connect → Storage → Clear Data
Then reopen app and grant permissions
```

### Fix 3: Check Battery Optimization
Some phones aggressively kill background apps:

```
Settings → Battery → Battery Optimization → Health Connect → Don't Optimize
```

### Fix 4: Update Dependencies
In terminal:
```bash
flutter clean
flutter pub get
flutter run
```

---

## 📋 Checklist for Testing

Before testing, ensure:

- [ ] Notification permission granted (Android 13+)
- [ ] Do Not Disturb mode is OFF
- [ ] Phone volume is ON
- [ ] App is not force-closed
- [ ] Appointment is >1 hour in future
- [ ] Console shows "Notification scheduled" message
- [ ] Battery optimization is disabled for the app

---

## 🎯 Expected Behavior

### When Booking an Appointment:

1. **Book appointment for 3:00 PM**
   - Console: `Notification scheduled for: 2024-03-20 14:00:00`

2. **At 2:00 PM (1 hour before)**
   - 📱 Notification appears:
     ```
     Appointment Reminder
     You have an appointment with Dr. Smith in 1 hour 
     at City General Hospital
     ```

3. **Tap notification**
   - Opens the app

### When Cancelling an Appointment:

1. **Cancel appointment**
   - Console: `Cancelled notification for appointment: [id]`

2. **Scheduled notification is removed**
   - Won't appear at reminder time

---

## ⚙️ Advanced Debugging

### Check if Notification Service is Initialized:
Add this to your code temporarily:
```dart
print('Notification service initialized: ${NotificationService()._isInitialized}');
```

### Manually Trigger Notification:
Use the test page (bell icon in dashboard) to send immediate test notification.

### Check Android Notification Settings:
```adb shell dumpsys notification | grep health_connect```

---

## 📞 Still Not Working?

### Collect This Information:

1. **Phone Model**: (e.g., Realme RMX3630)
2. **Android Version**: (e.g., Android 14)
3. **Console Logs**: Full output when booking appointment
4. **Permission Status**: Did you grant notification permission?
5. **Test Results**: Does the test notification work?

### Then:

1. Run the app in debug mode
2. Tap the bell icon → Test Notification
3. Share the console output
4. Check phone's notification log

---

## 💡 Pro Tips

1. **Test with immediate notifications first** (use test button)
2. **Keep app running in background** during testing
3. **Check notification shade** - sometimes they arrive silently
4. **Restart phone** if notifications seem stuck
5. **Rebuild app** after making notification changes

---

## ✅ Success Indicators

You'll know notifications are working when:

1. ✅ Test notification appears within 5 seconds
2. ✅ Console shows "Notification scheduled" message
3. ✅ Appointment reminder arrives exactly 1 hour before
4. ✅ Cancelling appointment prevents notification
5. ✅ Notifications work even when app is closed

---

**Quick Test Command:**
```bash
# Hot reload to apply changes
r

# Then tap bell icon → Send Test Notification
# Wait 5 seconds and check notification shade
```
