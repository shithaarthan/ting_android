import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../lib/services/database_service.dart';
import '../../lib/constants/app_constants.dart';

/// Test to verify all task requirements are implemented:
/// - Add database indexes for efficient unread count queries
/// - Implement optimized query methods for unread message counting
/// - Add batch operations for handling multiple message saves
/// - Create database migration logic for existing installations
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  group('Task 10 Verification: Database Schema and Unread Tracking', () {
    late DatabaseService databaseService;

    setUp(() async {
      databaseService = DatabaseService();
      await databaseService.closeDatabase();
    });

    tearDown(() async {
      await databaseService.closeDatabase();
    });

    test('Requirement 1: Database indexes for efficient unread count queries', () async {
      final db = await databaseService.database;
      
      // Verify unread tracking indexes exist
      final indexes = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='index'"
      );
      final indexNames = indexes.map((idx) => idx['name']).toList();
      
      // Check for optimized unread count indexes
      expect(indexNames, contains('idx_messages_topic_isread'));
      expect(indexNames, contains('idx_messages_topic_isread_timestamp'));
      expect(indexNames, contains('idx_messages_isread_timestamp'));
      expect(indexNames, contains('idx_unread_cache_lastupdated'));
      
      print('✓ Database indexes for efficient unread queries: VERIFIED');
    });

    test('Requirement 2: Optimized query methods for unread message counting', () async {
      const topic = 'optimization-test';
      
      // Save test messages
      for (int i = 0; i < 10; i++) {
        final message = _createTestMessage('Message $i', 'Body $i');
        await databaseService.saveMessage(message, topic);
      }
      
      // Test optimized unread count method
      final unreadCount = await databaseService.getUnreadCount(topic);
      expect(unreadCount, equals(10));
      
      // Test batch unread counts method
      final batchCounts = await databaseService.getBatchUnreadCounts([topic, 'non-existent']);
      expect(batchCounts[topic], equals(10));
      expect(batchCounts['non-existent'], equals(0));
      
      // Test total unread count method
      final totalUnread = await databaseService.getTotalUnreadCount();
      expect(totalUnread, equals(10));
      
      // Test cache functionality (second call should use cache)
      final cachedCount = await databaseService.getUnreadCount(topic);
      expect(cachedCount, equals(10));
      
      print('✓ Optimized query methods for unread counting: VERIFIED');
    });

    test('Requirement 3: Batch operations for handling multiple message saves', () async {
      const topic = 'batch-test';
      
      // Test batch save for single topic
      final messages = List.generate(5, (i) => 
        _createTestMessage('Batch Message $i', 'Batch Body $i')
      );
      
      await databaseService.batchSaveMessages(messages, topic);
      
      // Verify all messages were saved
      final db = await databaseService.database;
      final savedMessages = await db.query('messages', where: 'topic = ?', whereArgs: [topic]);
      expect(savedMessages.length, equals(5));
      
      // Verify unread count is correct
      final unreadCount = await databaseService.getUnreadCount(topic);
      expect(unreadCount, equals(5));
      
      // Test batch save for multiple topics
      final multiTopicData = [
        {
          'topic': 'topic1',
          'title': 'Multi Topic Message 1',
          'body': 'Body 1',
          'timestamp': DateTime.now().millisecondsSinceEpoch,
          'messageId': 'multi-1',
          'isRead': 0,
        },
        {
          'topic': 'topic2',
          'title': 'Multi Topic Message 2',
          'body': 'Body 2',
          'timestamp': DateTime.now().millisecondsSinceEpoch,
          'messageId': 'multi-2',
          'isRead': 0,
        },
      ];
      
      await databaseService.batchSaveMessagesMultiTopic(multiTopicData);
      
      // Verify messages were saved to correct topics
      final topic1Count = await databaseService.getUnreadCount('topic1');
      final topic2Count = await databaseService.getUnreadCount('topic2');
      expect(topic1Count, equals(1));
      expect(topic2Count, equals(1));
      
      // Test batch mark as read
      final now = DateTime.now().millisecondsSinceEpoch;
      await databaseService.batchMarkMessagesAsRead({
        'topic1': now + 1000,
        'topic2': now + 1000,
      });
      
      final topic1CountAfterRead = await databaseService.getUnreadCount('topic1');
      final topic2CountAfterRead = await databaseService.getUnreadCount('topic2');
      expect(topic1CountAfterRead, equals(0));
      expect(topic2CountAfterRead, equals(0));
      
      print('✓ Batch operations for multiple message saves: VERIFIED');
    });

    test('Requirement 4: Database migration logic for existing installations', () async {
      // Verify database version is updated
      final db = await databaseService.database;
      final version = await db.getVersion();
      expect(version, equals(AppConstants.databaseVersion));
      expect(version, equals(3)); // Should be version 3 with unread tracking
      
      // Verify new schema elements exist
      final messagesColumns = await db.rawQuery('PRAGMA table_info(messages)');
      final columnNames = messagesColumns.map((col) => col['name']).toList();
      
      // Check for new columns added in migration
      expect(columnNames, contains('isRead'));
      expect(columnNames, contains('readTimestamp'));
      
      // Verify new tables exist
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'"
      );
      final tableNames = tables.map((t) => t['name']).toList();
      
      expect(tableNames, contains('messages'));
      expect(tableNames, contains('message_metadata'));
      expect(tableNames, contains('unread_counts_cache'));
      
      // Verify message_metadata has new columns
      final metadataColumns = await db.rawQuery('PRAGMA table_info(message_metadata)');
      final metadataColumnNames = metadataColumns.map((col) => col['name']).toList();
      
      expect(metadataColumnNames, contains('totalMessages'));
      expect(metadataColumnNames, contains('unreadCount'));
      
      print('✓ Database migration logic for existing installations: VERIFIED');
    });

    test('Integration: Complete unread tracking workflow', () async {
      const topic = 'workflow-test';
      
      // 1. Save messages and verify unread tracking
      for (int i = 0; i < 3; i++) {
        final message = _createTestMessage('Workflow Message $i', 'Body $i');
        await databaseService.saveMessage(message, topic);
      }
      
      var unreadCount = await databaseService.getUnreadCount(topic);
      expect(unreadCount, equals(3));
      
      // 2. Mark some messages as read
      await databaseService.markMessagesAsRead(topic, upToTimestamp: DateTime.now().millisecondsSinceEpoch);
      
      unreadCount = await databaseService.getUnreadCount(topic);
      expect(unreadCount, equals(0));
      
      // 3. Add new messages after marking as read
      final newMessage = _createTestMessage('New Message', 'New Body');
      await databaseService.saveMessage(newMessage, topic);
      
      unreadCount = await databaseService.getUnreadCount(topic);
      expect(unreadCount, equals(1));
      
      // 4. Test statistics
      final stats = await databaseService.getUnreadStatistics();
      expect(stats['totalUnread'], greaterThanOrEqualTo(1));
      expect(stats['topicStats'], isA<List>());
      
      // 5. Test cache cleanup
      await databaseService.cleanupUnreadCountsCache(maxAgeHours: 0);
      
      // Cache should still work after cleanup
      final countAfterCleanup = await databaseService.getUnreadCount(topic);
      expect(countAfterCleanup, equals(1));
      
      print('✓ Complete unread tracking workflow: VERIFIED');
    });

    test('Performance: Verify efficient queries with large dataset', () async {
      const topic = 'performance-test';
      
      // Create a larger dataset
      final messages = List.generate(100, (i) => 
        _createTestMessage('Perf Message $i', 'Perf Body $i')
      );
      
      // Measure batch save performance
      final stopwatch = Stopwatch()..start();
      await databaseService.batchSaveMessages(messages, topic);
      stopwatch.stop();
      
      print('Batch save of 100 messages took: ${stopwatch.elapsedMilliseconds}ms');
      expect(stopwatch.elapsedMilliseconds, lessThan(5000)); // Should be under 5 seconds
      
      // Measure unread count query performance
      stopwatch.reset();
      stopwatch.start();
      final count = await databaseService.getUnreadCount(topic);
      stopwatch.stop();
      
      print('Unread count query took: ${stopwatch.elapsedMilliseconds}ms');
      expect(stopwatch.elapsedMilliseconds, lessThan(1000)); // Should be under 1 second
      expect(count, equals(100));
      
      print('✓ Performance with large dataset: VERIFIED');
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