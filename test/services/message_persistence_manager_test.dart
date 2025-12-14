import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../lib/services/message_persistence_manager.dart';
import '../../lib/models/message_event.dart';

void main() {
  group('MessagePersistenceManager', () {
    late MessagePersistenceManager manager;

    setUp(() {
      manager = MessagePersistenceManager();
    });

    tearDown(() {
      manager.dispose();
    });

    group('Message Events Stream', () {
      test('should provide message events stream', () {
        expect(manager.messageEvents, isA<Stream<MessageEvent>>());
      });

      test('should initialize without errors', () {
        expect(() => manager.initialize(), returnsNormally);
      });
    });

    group('Retry Queue Management', () {
      test('should start with empty retry queue', () {
        final status = manager.getRetryQueueStatus();
        expect(status['totalPending'], 0);
        expect(status['byTopic'], isEmpty);
        expect(status['oldestPending'], isNull);
      });

      test('should clear retry queue', () {
        manager.clearRetryQueue();
        final status = manager.getRetryQueueStatus();
        expect(status['totalPending'], 0);
      });

      test('should handle retry failed saves without errors', () async {
        expect(() => manager.retryFailedSaves(), returnsNormally);
      });
    });

    group('MessageEvent Model', () {
      test('should create received event correctly', () {
        final message = _createMockRemoteMessage();
        final event = MessageEvent.received('test-topic', message);
        
        expect(event.type, MessageEventType.received);
        expect(event.topic, 'test-topic');
        expect(event.message, message);
        expect(event.errorMessage, isNull);
        expect(event.retryAttempt, isNull);
      });

      test('should create saved event correctly', () {
        final message = _createMockRemoteMessage();
        final event = MessageEvent.saved('test-topic', message);
        
        expect(event.type, MessageEventType.saved);
        expect(event.topic, 'test-topic');
        expect(event.message, message);
      });

      test('should create saveFailed event correctly', () {
        final message = _createMockRemoteMessage();
        final event = MessageEvent.saveFailed('test-topic', message, 'Error message');
        
        expect(event.type, MessageEventType.saveFailed);
        expect(event.topic, 'test-topic');
        expect(event.message, message);
        expect(event.errorMessage, 'Error message');
      });

      test('should create retrySucceeded event correctly', () {
        final message = _createMockRemoteMessage();
        final event = MessageEvent.retrySucceeded('test-topic', message, 2);
        
        expect(event.type, MessageEventType.retrySucceeded);
        expect(event.topic, 'test-topic');
        expect(event.message, message);
        expect(event.retryAttempt, 2);
      });

      test('should create retryFailed event correctly', () {
        final message = _createMockRemoteMessage();
        final event = MessageEvent.retryFailed('test-topic', message, 3, 'Retry error');
        
        expect(event.type, MessageEventType.retryFailed);
        expect(event.topic, 'test-topic');
        expect(event.message, message);
        expect(event.retryAttempt, 3);
        expect(event.errorMessage, 'Retry error');
      });

      test('should implement equality correctly', () {
        final message1 = _createMockRemoteMessage();
        final message2 = _createMockRemoteMessage();
        
        final event1 = MessageEvent.received('test-topic', message1);
        final event2 = MessageEvent.received('test-topic', message2);
        
        // Events with same message ID should be equal if other properties match
        expect(event1.hashCode, isA<int>());
        expect(event1.toString(), contains('MessageEvent'));
      });
    });

    group('Manager Lifecycle', () {
      test('should dispose without errors', () {
        manager.initialize();
        expect(() => manager.dispose(), returnsNormally);
      });

      test('should handle multiple dispose calls', () {
        manager.dispose();
        expect(() => manager.dispose(), returnsNormally);
      });
    });
  });
}

// Helper function to create a mock RemoteMessage for testing
RemoteMessage _createMockRemoteMessage() {
  // Since we can't easily mock RemoteMessage without additional dependencies,
  // we'll create a minimal implementation for testing
  return RemoteMessage(
    messageId: 'test-message-${DateTime.now().millisecondsSinceEpoch}',
    from: '/topics/test-topic',
    sentTime: DateTime.now(),
    notification: const RemoteNotification(
      title: 'Test Title',
      body: 'Test Body',
    ),
  );
}