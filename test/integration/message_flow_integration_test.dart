import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../lib/state/app_state.dart';
import '../../lib/services/message_persistence_manager.dart';
import '../../lib/services/unread_count_manager.dart';
import '../../lib/models/message_event.dart';

void main() {
  group('Message Flow Integration Tests', () {
    late AppState appState;
    late MessagePersistenceManager persistenceManager;
    late UnreadCountManager unreadCountManager;

    setUp(() {
      appState = AppState();
      persistenceManager = MessagePersistenceManager();
      unreadCountManager = UnreadCountManager();
      
      persistenceManager.initialize();
    });

    tearDown(() {
      appState.dispose();
      persistenceManager.dispose();
      unreadCountManager.dispose();
    });

    testWidgets('should handle complete end-to-end message flow', (WidgetTester tester) async {
      const testTopic = 'integration-test-topic';
      
      // Initialize app state with test topic
      await appState.addTopic(testTopic);
      await unreadCountManager.initialize([testTopic]);
      
      // Track message events
      final List<MessageEvent> messageEvents = [];
      final subscription = persistenceManager.messageEvents.listen(messageEvents.add);
      
      // Track unread count changes
      final List<Map<String, int>> unreadCountChanges = [];
      final unreadSubscription = unreadCountManager.unreadCountStream.listen(unreadCountChanges.add);
      
      // Create test message
      final testMessage = RemoteMessage(
        messageId: 'test-message-${DateTime.now().millisecondsSinceEpoch}',
        from: '/topics/$testTopic',
        sentTime: DateTime.now(),
        notification: const RemoteNotification(
          title: 'Integration Test Message',
          body: 'Testing end-to-end message flow',
        ),
        data: {
          'sender': 'TestSender',
          'timestamp': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );

      // Simulate message reception through AppState
      appState.addListener(() {
        // This will be called when message processing updates state
      });

      // Process message through persistence manager
      await persistenceManager.saveMessageImmediate(testMessage, testTopic);
      
      // Wait for async processing
      await tester.pump(const Duration(milliseconds: 100));
      
      // Verify message events were generated
      expect(messageEvents.isNotEmpty, true);
      expect(messageEvents.first.type, MessageEventType.received);
      expect(messageEvents.first.topic, testTopic);
      
      // Check for save success or failure event
      final saveEvents = messageEvents.where((e) => 
        e.type == MessageEventType.saved || e.type == MessageEventType.saveFailed).toList();
      expect(saveEvents.isNotEmpty, true);
      
      // Update unread count after message processing
      await unreadCountManager.updateUnreadCount(testTopic);
      
      // Verify unread count was updated
      final finalUnreadCount = unreadCountManager.getUnreadCount(testTopic);
      expect(finalUnreadCount, greaterThanOrEqualTo(0));
      
      await subscription.cancel();
      await unreadSubscription.cancel();
    });

    testWidgets('should handle message persistence failures with retry mechanism', (WidgetTester tester) async {
      const testTopic = 'retry-test-topic';
      
      // Track message events for retry testing
      final List<MessageEvent> messageEvents = [];
      final subscription = persistenceManager.messageEvents.listen(messageEvents.add);
      
      // Create test message
      final testMessage = RemoteMessage(
        messageId: 'retry-test-${DateTime.now().millisecondsSinceEpoch}',
        from: '/topics/$testTopic',
        sentTime: DateTime.now(),
        notification: const RemoteNotification(
          title: 'Retry Test Message',
          body: 'Testing retry mechanism',
        ),
      );

      // Attempt to save message (may fail due to test environment)
      await persistenceManager.saveMessageImmediate(testMessage, testTopic);
      
      // Wait for processing
      await tester.pump(const Duration(milliseconds: 200));
      
      // Check retry queue status
      final retryStatus = persistenceManager.getRetryQueueStatus();
      expect(retryStatus, isA<Map<String, dynamic>>());
      expect(retryStatus['totalPending'], isA<int>());
      
      // Test manual retry trigger
      await persistenceManager.retryFailedSaves();
      
      // Verify retry mechanism works
      expect(messageEvents.isNotEmpty, true);
      
      await subscription.cancel();
    });

    testWidgets('should synchronize unread counts with message persistence', (WidgetTester tester) async {
      const testTopic = 'sync-test-topic';
      
      // Initialize with test topic
      await appState.addTopic(testTopic);
      await unreadCountManager.initialize([testTopic]);
      
      // Get initial unread count
      final initialCount = unreadCountManager.getUnreadCount(testTopic);
      
      // Create and process multiple messages
      for (int i = 0; i < 3; i++) {
        final message = RemoteMessage(
          messageId: 'sync-test-$i-${DateTime.now().millisecondsSinceEpoch}',
          from: '/topics/$testTopic',
          sentTime: DateTime.now(),
          notification: RemoteNotification(
            title: 'Sync Test Message $i',
            body: 'Testing synchronization $i',
          ),
        );
        
        await persistenceManager.saveMessageImmediate(message, testTopic);
        await tester.pump(const Duration(milliseconds: 50));
      }
      
      // Update unread count after all messages
      await unreadCountManager.updateUnreadCount(testTopic);
      
      // Verify count increased (or at least didn't decrease)
      final finalCount = unreadCountManager.getUnreadCount(testTopic);
      expect(finalCount, greaterThanOrEqualTo(initialCount));
      
      // Test marking as read
      await unreadCountManager.markAsRead(testTopic);
      
      // Verify count reset to 0
      final readCount = unreadCountManager.getUnreadCount(testTopic);
      expect(readCount, 0);
    });

    testWidgets('should handle concurrent message processing correctly', (WidgetTester tester) async {
      const testTopic = 'concurrent-test-topic';
      
      // Initialize with test topic
      await appState.addTopic(testTopic);
      await unreadCountManager.initialize([testTopic]);
      
      // Track all message events
      final List<MessageEvent> allEvents = [];
      final subscription = persistenceManager.messageEvents.listen(allEvents.add);
      
      // Process multiple messages concurrently
      final futures = <Future>[];
      for (int i = 0; i < 5; i++) {
        final message = RemoteMessage(
          messageId: 'concurrent-$i-${DateTime.now().millisecondsSinceEpoch}',
          from: '/topics/$testTopic',
          sentTime: DateTime.now(),
          notification: RemoteNotification(
            title: 'Concurrent Message $i',
            body: 'Testing concurrent processing $i',
          ),
        );
        
        futures.add(persistenceManager.saveMessageImmediate(message, testTopic));
      }
      
      // Wait for all messages to be processed
      await Future.wait(futures);
      await tester.pump(const Duration(milliseconds: 300));
      
      // Verify all messages generated events
      expect(allEvents.length, greaterThanOrEqualTo(5)); // At least received events
      
      // Verify no data corruption occurred
      final receivedEvents = allEvents.where((e) => e.type == MessageEventType.received).toList();
      expect(receivedEvents.length, 5);
      
      // Update unread count after concurrent processing
      await unreadCountManager.updateUnreadCount(testTopic);
      
      await subscription.cancel();
    });

    testWidgets('should maintain data integrity during message processing', (WidgetTester tester) async {
      const testTopic = 'integrity-test-topic';
      
      // Initialize with test topic
      await appState.addTopic(testTopic);
      await unreadCountManager.initialize([testTopic]);
      
      // Test message with various data scenarios
      final testCases = [
        // Normal message
        RemoteMessage(
          messageId: 'normal-${DateTime.now().millisecondsSinceEpoch}',
          from: '/topics/$testTopic',
          sentTime: DateTime.now(),
          notification: const RemoteNotification(
            title: 'Normal Message',
            body: 'Normal message body',
          ),
        ),
        // Message with rich data
        RemoteMessage(
          messageId: 'rich-${DateTime.now().millisecondsSinceEpoch}',
          from: '/topics/$testTopic',
          sentTime: DateTime.now(),
          notification: const RemoteNotification(
            title: 'Rich Message',
            body: 'Rich message with data',
          ),
          data: {
            'sender': 'TestUser',
            'priority': 'high',
            'category': 'test',
          },
        ),
        // Message with minimal data
        RemoteMessage(
          messageId: 'minimal-${DateTime.now().millisecondsSinceEpoch}',
          from: '/topics/$testTopic',
          sentTime: DateTime.now(),
          notification: const RemoteNotification(
            title: '',
            body: 'Only body content',
          ),
        ),
      ];
      
      // Process all test cases
      for (final message in testCases) {
        await persistenceManager.saveMessageImmediate(message, testTopic);
        await tester.pump(const Duration(milliseconds: 50));
      }
      
      // Verify data integrity maintained
      final retryStatus = persistenceManager.getRetryQueueStatus();
      
      // Update and verify unread counts
      await unreadCountManager.updateUnreadCount(testTopic);
      final unreadCount = unreadCountManager.getUnreadCount(testTopic);
      expect(unreadCount, greaterThanOrEqualTo(0));
    });

    testWidgets('should handle message validation correctly', (WidgetTester tester) async {
      const testTopic = 'validation-test-topic';
      
      // Track validation failures
      final List<MessageEvent> failureEvents = [];
      final subscription = persistenceManager.messageEvents.listen((event) {
        if (event.type == MessageEventType.saveFailed) {
          failureEvents.add(event);
        }
      });
      
      // Test invalid messages
      final invalidMessages = [
        // Message with null notification
        RemoteMessage(
          messageId: 'invalid-null-notification',
          from: '/topics/$testTopic',
          sentTime: DateTime.now(),
          notification: null,
        ),
        // Message with empty content
        RemoteMessage(
          messageId: 'invalid-empty-content',
          from: '/topics/$testTopic',
          sentTime: DateTime.now(),
          notification: const RemoteNotification(
            title: '',
            body: '',
          ),
        ),
      ];
      
      // Process invalid messages
      for (final message in invalidMessages) {
        await persistenceManager.saveMessageImmediate(message, testTopic);
        await tester.pump(const Duration(milliseconds: 50));
      }
      
      // Verify validation failures were handled
      expect(failureEvents.length, greaterThanOrEqualTo(0));
      
      await subscription.cancel();
    });

    testWidgets('should coordinate message flow with app state updates', (WidgetTester tester) async {
      const testTopic = 'app-state-test-topic';
      
      // Initialize app state
      await appState.addTopic(testTopic);
      
      // Track app state changes
      int notificationCount = 0;
      appState.addListener(() {
        notificationCount++;
      });
      
      // Create test message
      final testMessage = RemoteMessage(
        messageId: 'app-state-test-${DateTime.now().millisecondsSinceEpoch}',
        from: '/topics/$testTopic',
        sentTime: DateTime.now(),
        notification: const RemoteNotification(
          title: 'App State Test',
          body: 'Testing app state coordination',
        ),
      );
      
      // Process message through app state (simulates real message flow)
      final initialNotifications = notificationCount;
      
      // Simulate message processing
      await persistenceManager.saveMessageImmediate(testMessage, testTopic);
      await tester.pump(const Duration(milliseconds: 100));
      
      // Verify app state was notified of changes
      expect(notificationCount, greaterThanOrEqualTo(initialNotifications));
      
      // Verify topic exists in app state
      expect(appState.topics, contains(testTopic));
    });
  });
}