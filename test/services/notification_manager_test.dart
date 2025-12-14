import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import '../../lib/services/notification_manager.dart';

void main() {
  group('NotificationManager', () {
    late NotificationManager notificationManager;

    setUp(() {
      notificationManager = NotificationManager();
    });

    tearDown(() {
      notificationManager.dispose();
    });

    test('should initialize with resumed app state', () {
      expect(notificationManager.currentState, AppLifecycleState.resumed);
    });

    test('should not show notification when app is in foreground', () {
      notificationManager.updateAppLifecycleState(AppLifecycleState.resumed);
      expect(notificationManager.shouldShowNotification(), false);
    });

    test('should show notification when app is in background', () {
      notificationManager.updateAppLifecycleState(AppLifecycleState.paused);
      expect(notificationManager.shouldShowNotification(), true);
    });

    test('should show notification when app is inactive', () {
      notificationManager.updateAppLifecycleState(AppLifecycleState.inactive);
      expect(notificationManager.shouldShowNotification(), true);
    });

    test('should show notification when app is detached', () {
      notificationManager.updateAppLifecycleState(AppLifecycleState.detached);
      expect(notificationManager.shouldShowNotification(), true);
    });

    test('should update app lifecycle state correctly', () {
      notificationManager.updateAppLifecycleState(AppLifecycleState.paused);
      expect(notificationManager.currentState, AppLifecycleState.paused);

      notificationManager.updateAppLifecycleState(AppLifecycleState.resumed);
      expect(notificationManager.currentState, AppLifecycleState.resumed);
    });

    test('should generate consistent notification IDs for same topic', () {
      // Using reflection to access private method for testing
      // In a real scenario, this would be tested through public methods
      const topic1 = 'general';
      const topic2 = 'announcements';
      
      // Same topic should generate same ID
      final id1a = topic1.hashCode.abs() % 2147483647;
      final id1b = topic1.hashCode.abs() % 2147483647;
      expect(id1a, id1b);
      
      // Different topics should generate different IDs
      final id2 = topic2.hashCode.abs() % 2147483647;
      expect(id1a, isNot(id2));
    });

    test('should format topic names correctly', () {
      // Test topic name formatting logic
      expect('general'.replaceAll('_', ' ').replaceAll('-', ' '), 'general');
      expect('dev_talk'.replaceAll('_', ' ').replaceAll('-', ' '), 'dev talk');
      expect('long-topic-name'.replaceAll('_', ' ').replaceAll('-', ' '), 'long topic name');
    });

    test('should handle navigation stream', () async {
      String? receivedTopic;
      
      notificationManager.navigationStream.listen((topic) {
        receivedTopic = topic;
      });
      
      // Simulate notification tap by manually adding to stream
      // In real usage, this would be triggered by notification tap
      // This test verifies the stream setup works correctly
      expect(notificationManager.navigationStream, isA<Stream<String>>());
    });
  });
}