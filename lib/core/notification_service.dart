import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  Future<void> init() async {
    if (_isInitialized) return;

    // Initialize timezone
    tz.initializeTimeZones();

    // Android initialization settings
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    // iOS initialization settings
    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    // Combined initialization settings
    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    // Initialize the plugin
    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: onNotificationResponse,
    );

    // Request permissions
    await requestPermissions();

    _isInitialized = true;
    print('Notification service initialized');
  }

  Future<void> requestPermissions() async {
    // Android 13+ requires explicit permission
    final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
        flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    if (androidImplementation != null) {
      final bool? granted = await androidImplementation.requestNotificationsPermission();
      print('Android notification permission: $granted');
    }

    // iOS permissions
    final IOSFlutterLocalNotificationsPlugin? iosImplementation =
        flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();

    if (iosImplementation != null) {
      await iosImplementation.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
    }
  }

  void onNotificationResponse(NotificationResponse response) {
    print('Notification tapped: ${response.payload}');
    // Handle notification tap - could navigate to appointment details
  }

  /// Schedule an appointment reminder notification
  Future<void> scheduleAppointmentReminder({
    required String appointmentId,
    required String title,
    required String body,
    required DateTime scheduledTime,
  }) async {
    if (!_isInitialized) {
      await init();
    }

    // Ensure the scheduled time is in the future
    if (scheduledTime.isBefore(DateTime.now())) {
      print('Cannot schedule notification in the past');
      return;
    }

    // Convert to timezone location
    final tz.TZDateTime tzScheduledTime = tz.TZDateTime.from(scheduledTime, tz.local);

    // Android notification details
    const AndroidNotificationDetails androidNotificationDetails =
        AndroidNotificationDetails(
      'appointment_reminders', // Channel ID
      'Appointment Reminders', // Channel name
      channelDescription: 'Reminders for upcoming doctor appointments',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      autoCancel: false,
      ongoing: false,
      showWhen: true,
      category: AndroidNotificationCategory.reminder,
      visibility: NotificationVisibility.public,
    );

    // iOS notification details
    const DarwinNotificationDetails iosNotificationDetails =
        DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      interruptionLevel: InterruptionLevel.timeSensitive,
    );

    // Combined notification details
    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidNotificationDetails,
      iOS: iosNotificationDetails,
    );

    // Schedule the notification
    await flutterLocalNotificationsPlugin.zonedSchedule(
      appointmentId.hashCode, // Unique ID for this notification
      title,
      body,
      tzScheduledTime,
      notificationDetails,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );

    print('Appointment reminder scheduled for: $scheduledTime');
  }

  /// Cancel a specific notification
  Future<void> cancelNotification(String appointmentId) async {
    await flutterLocalNotificationsPlugin.cancel(appointmentId.hashCode);
    print('Cancelled notification for appointment: $appointmentId');
  }

  /// Cancel all notifications
  Future<void> cancelAllNotifications() async {
    await flutterLocalNotificationsPlugin.cancelAll();
    print('Cancelled all notifications');
  }

  /// Show an instant notification for new smart plan
  Future<void> showSmartPlanNotification({
    required String planId,
    required String title,
    required String body,
  }) async {
    try {
      if (!_isInitialized) {
        print('Initializing notification service...');
        await init();
      }

      print('Showing Smart Plan Notification:');
      print('  - Plan ID: $planId');
      print('  - Title: $title');
      print('  - Body: $body');

      // Android notification details
      const AndroidNotificationDetails androidNotificationDetails =
          AndroidNotificationDetails(
        'smart_plan_notifications', // Channel ID
        'Smart Plan Notifications', // Channel name
        channelDescription: 'Notifications for new smart care plans',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
        autoCancel: true,
        ongoing: false,
        showWhen: true,
        category: AndroidNotificationCategory.promo,
        visibility: NotificationVisibility.public,
        enableVibration: true,
        playSound: true,
      );

      // iOS notification details
      const DarwinNotificationDetails iosNotificationDetails =
          DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.active,
      );

      // Combined notification details
      const NotificationDetails notificationDetails = NotificationDetails(
        android: androidNotificationDetails,
        iOS: iosNotificationDetails,
      );

      final int notificationId = planId.hashCode;
      print('  - Notification ID: $notificationId');

      // Show the notification
      await flutterLocalNotificationsPlugin.show(
        notificationId,
        title,
        body,
        notificationDetails,
        payload: planId,
      );

      print('Smart plan notification shown successfully');
    } catch (e) {
      print('ERROR showing smart plan notification: $e');
      rethrow;
    }
  }

  /// Create notification channel for Android (required for Android 8.0+)
  Future<void> createNotificationChannel() async {
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'appointment_reminders', // Channel ID
      'Appointment Reminders', // Channel name
      description: 'Reminders for upcoming doctor appointments',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    );

    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }

  /// Create notification channel for Smart Plan notifications
  Future<void> createSmartPlanNotificationChannel() async {
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'smart_plan_notifications', // Channel ID
      'Smart Plan Notifications', // Channel name
      description: 'Notifications for new smart care plans',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    );

    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }
}
