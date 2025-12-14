import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../lib/services/message_persistence_manager.dart';
import '../../lib/models/message_event.dart';

void main() {
  group('MessagePersistenceManager Integration Tests', () {
    late MessagePersistenceManager manager;

    setUp(() {
      manager = MessagePersistenceManager();
      manager.initialize();
    });

    tearDown(() {
      manager.dispose();
    });

    testWidgets('should handle message events stream in real-time', (WidgetTester tester) async {
      final events = <MessageEvent>[];
      final subscription = manager.messageEvents.listen(events.add);

      // Create a test message
      final message = RemoteMessage(
        messageId: 'integration-test-${DateTime.now().millisecondsSinceEpoch}',
        from: '/topics/integration-test',
        sentTime: DateTime.now(),
        notification: const RemoteNotification(
          title: 'Integration Test',
          body: 'Testing message persistence',
        ),
      );

      // This will likely fail due to database not being initialized in test environment
      // but it tests the stream functionality
      try {
        await manager.saveMessageImmediate(message, 'integration-test');
      } catch (e) {
        // Expected to fail in test environment without proper database setup
      }

      // Wait for events to be processed
      await tester.pump(const Duration(milliseconds: 100));

      // Should have at least received event
      expect(events.isNotEmpty, true);
      if (events.isNotEmpty) {
        expect(events.first.type, MessageEventType.received);
        expect(events.first.topic, 'integration-test');
      }

      await subscription.cancel();
    });

    test('should manage retry queue correctly', () async {
      // Test retry queue management
      var status = manager.getRetryQueueStatus();
      expect(status['totalPending'], 0);

      // Clear empty queue should work
      manager.clearRetryQueue();
      
      status = manager.getRetryQueueStatus();
      expect(status['totalPending'], 0);

      // Retry with empty queue should work
      await manager.retryFailedSaves();
    });

    test('should handle concurrent operations', () async {
      final futures = <Future>[];
      
      // Start multiple operations concurrently
      for (int i = 0; i < 5; i++) {
        futures.add(manager.retryFailedSaves());
      }
      
      // Should complete without errors
      await Future.wait(futures);
      
      // Queue status should be consistent
      final status = manager.getRetryQueueStatus();
      expect(status, isA<Map<String, dynamic>>());
    });

    test('should handle rapid initialization and disposal', () {
      for (int i = 0; i < 3; i++) {
        final testManager = MessagePersistenceManager();
        testManager.initialize();
        testManager.dispose();
      }
    });
  });
}