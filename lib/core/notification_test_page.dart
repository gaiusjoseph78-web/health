import 'package:flutter/material.dart';
import 'notification_service.dart';

/// Test page to verify notifications are working
class NotificationTestPage extends StatelessWidget {
  const NotificationTestPage({super.key});

  Future<void> _testImmediateNotification(BuildContext context) async {
    try {
      print('Testing immediate notification...');
      
      final scheduledTime = DateTime.now().add(const Duration(seconds: 5));
      
      await NotificationService().scheduleAppointmentReminder(
        appointmentId: 'test_123',
        title: 'Test Notification',
        body: 'If you see this, notifications are working! 🎉',
        scheduledTime: scheduledTime,
      );
      
      print('Test notification scheduled for 5 seconds from now');
      
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Test notification scheduled! Check in 5 seconds...'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print('Error scheduling test notification: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _testCancelNotification(BuildContext context) async {
    try {
      print('Cancelling test notification...');
      await NotificationService().cancelNotification('test_123');
      
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Test notification cancelled'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      print('Error cancelling notification: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notification Test'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.notifications_active,
              size: 100,
              color: Colors.blue,
            ),
            const SizedBox(height: 32),
            const Text(
              'Notification Testing Tool',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Tap the button below to test if notifications are working',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 48),
            ElevatedButton.icon(
              onPressed: () => _testImmediateNotification(context),
              icon: const Icon(Icons.notification_add),
              label: const Text('Send Test Notification'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => _testCancelNotification(context),
              icon: const Icon(Icons.cancel),
              label: const Text('Cancel Test Notification'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
              ),
            ),
            const SizedBox(height: 32),
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text(
                '💡 Tips:\n'
                '1. Make sure you granted notification permissions\n'
                '2. Check your phone\'s notification settings\n'
                '3. Ensure Do Not Disturb mode is off\n'
                '4. Wait at least 5 seconds after tapping the button',
                style: TextStyle(fontSize: 14),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
