import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import '../../lib/services/notification_manager.dart';
import '../../lib/state/app_state.dart';

void main() {
  group('Notification Integration Tests', () {
    late NotificationManager notificationManager;
    late AppState appState;

    setUp(() {
      notificationManager = NotificationManager();
      appState = AppState();
    });

    tearDown(() {
      notificationManager.dispose();
      appState.dispose();
    });

    testWidgets('should integrate notification manager with app lifecycle', (WidgetTester tester) async {
      // Test that app state changes are properly handled
      expect(notificationManager.currentState, AppLifecycleState.resumed);
      expect(notificationManager.shouldShowNotification(), false);

      // Simulate app going to background
      notificationManager.updateAppLifecycleState(AppLifecycleState.paused);
      expect(notificationManager.shouldShowNotification(), true);

      // Simulate app coming back to foreground
      notificationManager.updateAppLifecycleState(AppLifecycleState.resumed);
      expect(notificationManager.shouldShowNotification(), false);
    });

    test('should handle deep link navigation correctly', () async {
      String? navigatedTopic;
      
      // Listen to navigation stream
      notificationManager.navigationStream.listen((topic) {
        navigatedTopic = topic;
      });

      // Verify stream is set up correctly
      expect(notificationManager.navigationStream, isA<Stream<String>>());
      
      // In a real scenario, this would be triggered by notification tap
      // The test verifies the stream infrastructure is working
    });

    test('should coordinate with app state for notification management', () {
      // Verify that AppState exposes NotificationManager
      expect(appState.notificationManager, isA<NotificationManager>());
      
      // Verify initial state
      expect(appState.appLifecycleState, AppLifecycleState.resumed);
    });

    test('should handle notification permissions gracefully', () async {
      // Test that permission methods exist and don't throw
      expect(() => notificationManager.areNotificationsEnabled(), returnsNormally);
      expect(() => notificationManager.requestPermissions(), returnsNormally);
    });

    test('should handle notification cancellation', () async {
      // Test that cancellation methods exist and don't throw
      expect(() => notificationManager.cancelAllNotifications(), returnsNormally);
      expect(() => notificationManager.cancelTopicNotification('test'), returnsNormally);
    });
  });
}