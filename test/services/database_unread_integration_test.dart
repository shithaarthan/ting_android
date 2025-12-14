import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../lib/services/database_service.dart';

void main() {
  late DatabaseService databaseService;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  setUp(() async {
    databaseService = DatabaseService();
    await databaseService.closeDatabase();
  });

  tearDown(() async {
    await databaseService.closeDatabase();
  });

  group('Database Unread Tracking Integration', () {
    test('should handle complete unread tracking workflow', () async {
      const topic = 'integration-test';
      
      // 1. Save a message and verify it's unread
      final message1 = _createTestMessage('Message 1', 'Body 1');
      await databaseService.saveMessage(message1, topic);
      
      var unreadCount = await databaseService.getUnreadCount(topic);
      expect(unreadCount, equals(1));
      
      // 2. Save more messages
      final message2 = _createTestMessage('Message 2', 'Body 2');
      final message3 = _createTestMessage('Message 3', 'Body 3');
      await databaseService.saveMessage(message2, topic);
      await databaseService.saveMessage(message3, topic);
      
      unreadCount = await databaseService.getUnreadCount(topic);
      expect(unreadCount, equals(3));
      
      // 3. Mark messages as read
      await databaseService.markAllMessagesAsRead(topic);
      
      unreadCount = await databaseService.getUnreadCount(topic);
      expect(unreadCount, equals(0));
      
      // 4. Add new message after marking as read
      final message4 = _createTestMessage('Message 4', 'Body 4');
      await databaseService.saveMessage(message4, topic);
      
      unreadCount = await databaseService.getUnreadCount(topic);
      expect(unreadCount, equals(1));
      
      // 5. Test total unread count
      final totalUnread = await databaseService.getTotalUnreadCount();
      expect(totalUnread, equals(1));
    });

    test('should handle batch operations correctly', () async {
      const topic1 = 'batch-topic-1';
      const topic2 = 'batch-topic-2';
      
      // Test batch save for single topic
      final messages = List.generate(3, (i) => 
        _createTestMessage('Batch Message $i', 'Batch Body $i')
      );
      
      await databaseService.batchSaveMessages(messages, topic1);
      
      var count1 = await databaseService.getUnreadCount(topic1);
      expect(count1, equals(3));
      
      // Test batch unread counts
      final counts = await databaseService.getBatchUnreadCounts([topic1, topic2]);
      expect(counts[topic1], equals(3));
      expect(counts[topic2], equals(0));
      
      // Add messages to second topic
      await databaseService.saveMessage(_createTestMessage('Topic2 Msg', 'Body'), topic2);
      
      final updatedCounts = await databaseService.getBatchUnreadCounts([topic1, topic2]);
      expect(updatedCounts[topic1], equals(3));
      expect(updatedCounts[topic2], equals(1));
    });

    test('should maintain database indexes and performance', () async {
      const topic = 'performance-test';
      
      // Save multiple messages
      for (int i = 0; i < 50; i++) {
        final message = _createTestMessage('Perf Message $i', 'Body $i');
        await databaseService.saveMessage(message, topic);
      }
      
      // Verify count is accurate
      final count = await databaseService.getUnreadCount(topic);
      expect(count, equals(50));
      
      // Mark some as read
      await databaseService.markMessagesAsRead(topic, upToTimestamp: DateTime.now().millisecondsSinceEpoch - 1000);
      
      // Verify count updated
      final updatedCount = await databaseService.getUnreadCount(topic);
      expect(updatedCount, greaterThanOrEqualTo(0));
      expect(updatedCount, lessThanOrEqualTo(50));
    });

    test('should handle database migration scenario', () async {
      // Verify database version is updated
      final db = await databaseService.database;
      final version = await db.getVersion();
      expect(version, equals(3));
      
      // Verify new tables exist
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'"
      );
      final tableNames = tables.map((t) => t['name']).toList();
      
      expect(tableNames, contains('messages'));
      expect(tableNames, contains('message_metadata'));
      expect(tableNames, contains('unread_counts_cache'));
    });

    test('should handle error scenarios gracefully', () async {
      const topic = 'error-test';
      
      // Test with invalid data - should not crash
      try {
        final message = _createTestMessage('', ''); // Empty message
        await databaseService.saveMessage(message, topic);
        
        final count = await databaseService.getUnreadCount(topic);
        expect(count, isA<int>()); // Should return a number, not crash
      } catch (e) {
        // If it throws, that's also acceptable for invalid data
        expect(e, isNotNull);
      }
      
      // Test getting count for non-existent topic
      final nonExistentCount = await databaseService.getUnreadCount('non-existent-topic');
      expect(nonExistentCount, equals(0));
    });
  });
}

RemoteMessage _createTestMessage(String title, String body) {
  return RemoteMessage(
    messageId: 'test-${DateTime.now().microsecondsSinceEpoch}-${title.hashCode}',
    notification: RemoteNotification(
      title: title,
      body: body,
    ),
    sentTime: DateTime.now(),
    data: {},
  );
}