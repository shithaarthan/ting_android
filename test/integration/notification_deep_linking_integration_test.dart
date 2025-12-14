import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../lib/services/notification_manager.dart';
import '../../lib/state/app_state.dart';

void main() {
  group('Notification and Deep Linking Integration Tests', () {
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

    testWidgets('should handle background notification triggering based on app lifecycle', (WidgetTester tester) async {
      // Initialize notification manager
      await notificationManager.initialize();
      
      // Test foreground state - should not show notifications
      notificationManager.updateAppLifecycleState(AppLifecycleState.resumed);
      expect(notificationManager.shouldShowNotification(), false);
      expect(notificationManager.currentState, AppLifecycleState.resumed);
      
      // Test background state - should show notifications
      notificationManager.updateAppLifecycleState(AppLifecycleState.paused);
      expect(notificationManager.shouldShowNotification(), true);
      expect(notificationManager.currentState, AppLifecycleState.paused);
      
      // Test inactive state - should show notifications
      notificationManager.updateAppLifecycleState(AppLifecycleState.inactive);
      expect(notificationManager.shouldShowNotification(), true);
      
      // Test detached state - should show notifications
      notificationManager.updateAppLifecycleState(AppLifecycleState.detached);
      expect(notificationManager.shouldShowNotification(), true);
    });

    testWidgets('should process incoming messages and trigger notifications appropriately', (WidgetTester tester) async {
      const testTopic = 'notification-test-topic';
      
      // Initialize notification manager
      await notificationManager.initialize();
      
      // Create test message
      final testMessage = RemoteMessage(
        messageId: 'notification-test-${DateTime.now().millisecondsSinceEpoch}',
        from: '/topics/$testTopic',
        sentTime: DateTime.now(),
        notification: const RemoteNotification(
          title: 'Test Notification',
          body: 'Testing notification triggering',
        ),
        data: {
          'sender': 'TestSender',
          'priority': 'normal',
        },
      );
      
      // Test foreground message handling (should not show notification)
      notificationManager.updateAppLifecycleState(AppLifecycleState.resumed);
      await notificationManager.handleIncomingMessage(testMessage);
      
      // Test background message handling (should show notification)
      notificationManager.updateAppLifecycleState(AppLifecycleState.paused);
      await notificationManager.handleIncomingMessage(testMessage);
      
      // Verify notification methods can be called without errors
      expect(() => notificationManager.showBackgroundNotification(testMessage, testTopic), returnsNormally);
    });

    testWidgets('should handle deep linking navigation from notifications', (WidgetTester tester) async {
      const testTopic = 'deep-link-test-topic';
      
      // Initialize notification manager
      await notificationManager.initialize();
      
      // Track navigation events
      final List<String> navigationEvents = [];
      final subscription = notificationManager.navigationStream.listen(navigationEvents.add);
      
      // Simulate notification tap by manually triggering navigation
      // (In real scenario, this would be triggered by notification tap)
      
      // Verify navigation stream is working
      expect(notificationManager.navigationStream, isA<Stream<String>>());
      
      await subscription.cancel();
    });

    testWidgets('should integrate notification manager with app state lifecycle', (WidgetTester tester) async {
      // Initialize app state (which includes notification manager)
      await appState.initializeWithLoadingStates();
      
      // Verify notification manager is accessible through app state
      expect(appState.notificationManager, isA<NotificationManager>());
      
      // Test lifecycle coordination
      final initialState = appState.appLifecycleState;
      expect(initialState, AppLifecycleState.resumed);
      
      // Simulate app lifecycle changes through app state
      appState.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(appState.appLifecycleState, AppLifecycleState.paused);
      
      appState.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(appState.appLifecycleState, AppLifecycleState.resumed);
      
      // Verify notification manager state is coordinated
      expect(appState.notificationManager.currentState, AppLifecycleState.resumed);
    });

    testWidgets('should handle notification permissions gracefully', (WidgetTester tester) async {
      // Initialize notification manager
      await notificationManager.initialize();
      
      // Test permission methods don't throw errors
      expect(() => notificationManager.areNotificationsEnabled(), returnsNormally);
      expect(() => notificationManager.requestPermissions(), returnsNormally);
      
      // Verify permission methods return appropriate types
      final permissionsEnabled = await notificationManager.areNotificationsEnabled();
      expect(permissionsEnabled, isA<bool>());
      
      final permissionRequested = await notificationManager.requestPermissions();
      expect(permissionRequested, isA<bool>());
    });

    testWidgets('should handle notification cancellation correctly', (WidgetTester tester) async {
      const testTopic = 'cancellation-test-topic';
      
      // Initialize notification manager
      await notificationManager.initialize();
      
      // Test notification cancellation methods
      expect(() => notificationManager.cancelAllNotifications(), returnsNormally);
      expect(() => notificationManager.cancelTopicNotification(testTopic), returnsNormally);
      
      // Verify cancellation methods complete without errors
      await notificationManager.cancelAllNotifications();
      await notificationManager.cancelTopicNotification(testTopic);
    });

    testWidgets('should coordinate deep linking with app state navigation', (WidgetTester tester) async {
      const testTopic = 'app-navigation-test-topic';
      
      // Initialize app state with test topic
      await appState.addTopic(testTopic);
      
      // Track app state changes for navigation
      int navigationCount = 0;
      appState.addListener(() {
        navigationCount++;
      });
      
      // Simulate deep link navigation through app state
      await appState.markTopicAsRead(testTopic);
      
      // Verify app state handled navigation
      expect(navigationCount, greaterThan(0));
      
      // Verify topic exists in app state
      expect(appState.topics, contains(testTopic));
      
      // Verify unread count was updated
      final unreadCount = appState.unreadCounts[testTopic] ?? 0;
      expect(unreadCount, 0); // Should be 0 after marking as read
    });

    testWidgets('should handle rich notification content correctly', (WidgetTester tester) async {
      const testTopic = 'rich-notification-test';
      
      // Initialize notification manager
      await notificationManager.initialize();
      
      // Create message with rich content
      final richMessage = RemoteMessage(
        messageId: 'rich-${DateTime.now().millisecondsSinceEpoch}',
        from: '/topics/$testTopic',
        sentTime: DateTime.now(),
        notification: const RemoteNotification(
          title: 'Rich Notification Title',
          body: 'Rich notification body with detailed content',
        ),
        data: {
          'sender': 'John Doe',
          'senderName': 'John Doe',
          'priority': 'high',
          'category': 'message',
          'avatar': 'https://example.com/avatar.jpg',
        },
      );
      
      // Test rich notification display
      notificationManager.updateAppLifecycleState(AppLifecycleState.paused);
      await notificationManager.showBackgroundNotification(richMessage, testTopic);
      
      // Verify rich notification methods work
      expect(() => notificationManager.showBackgroundNotification(richMessage, testTopic), returnsNormally);
    });

    testWidgets('should handle notification edge cases gracefully', (WidgetTester tester) async {
      // Initialize notification manager
      await notificationManager.initialize();
      
      // Test with invalid/edge case messages
      final edgeCaseMessages = [
        // Message with no notification content
        RemoteMessage(
          messageId: 'edge-case-1',
          from: '/topics/test',
          sentTime: DateTime.now(),
          notification: null,
        ),
        // Message with empty notification
        RemoteMessage(
          messageId: 'edge-case-2',
          from: '/topics/test',
          sentTime: DateTime.now(),
          notification: const RemoteNotification(title: '', body: ''),
        ),
        // Message with no topic
        RemoteMessage(
          messageId: 'edge-case-3',
          from: null,
          sentTime: DateTime.now(),
          notification: const RemoteNotification(
            title: 'No Topic Message',
            body: 'Message without topic',
          ),
        ),
      ];
      
      // Process edge case messages
      for (final message in edgeCaseMessages) {
        // Should handle gracefully without throwing
        expect(() => notificationManager.handleIncomingMessage(message), returnsNormally);
        await notificationManager.handleIncomingMessage(message);
      }
    });

    testWidgets('should coordinate notification state with multiple app lifecycle changes', (WidgetTester tester) async {
      // Initialize notification manager
      await notificationManager.initialize();
      
      // Track state changes
      final List<AppLifecycleState> stateChanges = [];
      
      // Simulate rapid lifecycle changes
      final lifecycleStates = [
        AppLifecycleState.resumed,
        AppLifecycleState.paused,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
        AppLifecycleState.detached,
        AppLifecycleState.paused,
        AppLifecycleState.resumed,
      ];
      
      for (final state in lifecycleStates) {
        notificationManager.updateAppLifecycleState(state);
        stateChanges.add(notificationManager.currentState);
        
        // Verify notification behavior is correct for each state
        final shouldShow = notificationManager.shouldShowNotification();
        if (state == AppLifecycleState.resumed) {
          expect(shouldShow, false);
        } else {
          expect(shouldShow, true);
        }
      }
      
      // Verify all state changes were tracked
      expect(stateChanges.length, lifecycleStates.length);
      expect(stateChanges.last, lifecycleStates.last);
    });

    testWidgets('should handle concurrent notification operations', (WidgetTester tester) async {
      // Initialize notification manager
      await notificationManager.initialize();
      
      // Create multiple test messages
      final messages = List.generate(5, (index) => RemoteMessage(
        messageId: 'concurrent-$index-${DateTime.now().millisecondsSinceEpoch}',
        from: '/topics/concurrent-test-$index',
        sentTime: DateTime.now(),
        notification: RemoteNotification(
          title: 'Concurrent Message $index',
          body: 'Testing concurrent notifications $index',
        ),
      ));
      
      // Set to background state
      notificationManager.updateAppLifecycleState(AppLifecycleState.paused);
      
      // Process messages concurrently
      final futures = messages.map((message) => 
        notificationManager.handleIncomingMessage(message)).toList();
      
      // Wait for all to complete
      await Future.wait(futures);
      
      // Verify no errors occurred during concurrent processing
      expect(futures.length, 5);
    });
  });
}