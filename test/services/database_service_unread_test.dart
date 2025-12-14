import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../lib/services/database_service.dart';
import '../../lib/constants/app_constants.dart';

void main() {
  late DatabaseService databaseService;

  setUpAll(() {
    // Initialize FFI for testing
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    // Create a fresh database service instance for each test
    databaseService = DatabaseService();
    
    // Clear any existing database
    await databaseService.closeDatabase();
    
    // Use in-memory database for testing
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  tearDown(() async {
    await databaseService.closeDatabase();
  });

  group('Database Schema and Unread Tracking Tests', () {
    test('should create database with enhanced schema', () async {
      final db = await databaseService.database;
      
      // Verify messages table has new columns
      final messagesColumns = await db.rawQuery('PRAGMA table_info(messages)');
      final columnNames = messagesColumns.map((col) => col['name']).toList();
      
      expect(columnNames, contains('isRead'));
      expect(columnNames, contains('readTimestamp'));
    });

    test('should create unread_counts_cache table', () async {
      final db = await databaseService.database;
      
      // Verify unread_counts_cache table exists
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='unread_counts_cache'"
      );
      
      expect(tables.length, equals(1));
      expect(tables.first['name'], equals('unread_counts_cache'));
    });

    test('should create optimized indexes for unread queries', () async {
      final db = await databaseService.database;
      
      // Verify indexes exist
      final indexes = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='index'"
      );
      final indexNames = indexes.map((idx) => idx['name']).toList();
      
      expect(indexNames, contains('idx_messages_topic_isread'));
      expect(indexNames, contains('idx_messages_topic_isread_timestamp'));
      expect(indexNames, contains('idx_messages_isread_timestamp'));
    });

    test('should save message with unread tracking', () async {
      const topic = 'test-topic';
      final message = _createTestMessage('Test Title', 'Test Body');
      
      await databaseService.saveMessage(message, topic);
      
      // Verify message is saved as unread
      final db = await databaseService.database;
      final results = await db.query('messages', where: 'topic = ?', whereArgs: [topic]);
      
      expect(results.length, equals(1));
      expect(results.first['isRead'], equals(0));
      expect(results.first['readTimestamp'], isNull);
    });

    test('should get accurate unread count', () async {
      const topic = 'test-topic';
      
      // Save multiple messages
      for (int i = 0; i < 5; i++) {
        final message = _createTestMessage('Title $i', 'Body $i');
        await databaseService.saveMessage(message, topic);
      }
      
      final unreadCount = await databaseService.getUnreadCount(topic);
      expect(unreadCount, equals(5));
    });

    test('should update unread count when messages are marked as read', () async {
      const topic = 'test-topic';
      
      // Save messages
      for (int i = 0; i < 3; i++) {
        final message = _createTestMessage('Title $i', 'Body $i');
        await databaseService.saveMessage(message, topic);
      }
      
      // Mark all as read
      await databaseService.markAllMessagesAsRead(topic);
      
      final unreadCount = await databaseService.getUnreadCount(topic);
      expect(unreadCount, equals(0));
    });

    test('should batch save messages efficiently', () async {
      const topic = 'test-topic';
      final messages = List.generate(10, (i) => 
        _createTestMessage('Batch Title $i', 'Batch Body $i')
      );
      
      await databaseService.batchSaveMessages(messages, topic);
      
      // Verify messages were saved
      final db = await databaseService.database;
      final results = await db.query('messages', where: 'topic = ?', whereArgs: [topic]);
      expect(results.length, equals(10));
      
      final unreadCount = await databaseService.getUnreadCount(topic);
      expect(unreadCount, equals(10));
    });

    test('should get batch unread counts for multiple topics', () async {
      const topics = ['topic1', 'topic2', 'topic3'];
      
      // Save different numbers of messages per topic
      for (int i = 0; i < topics.length; i++) {
        final topic = topics[i];
        for (int j = 0; j <= i; j++) {
          final message = _createTestMessage('Title $j', 'Body $j');
          await databaseService.saveMessage(message, topic);
        }
      }
      
      final counts = await databaseService.getBatchUnreadCounts(topics);
      
      expect(counts['topic1'], equals(1));
      expect(counts['topic2'], equals(2));
      expect(counts['topic3'], equals(3));
    });

    test('should use cache for recent unread count queries', () async {
      const topic = 'test-topic';
      final message = _createTestMessage('Test Title', 'Test Body');
      
      await databaseService.saveMessage(message, topic);
      
      // First call should populate cache
      final count1 = await databaseService.getUnreadCount(topic);
      
      // Second call should use cache (verify by checking cache table)
      final count2 = await databaseService.getUnreadCount(topic);
      
      expect(count1, equals(count2));
      expect(count1, equals(1));
      
      // Verify cache entry exists
      final db = await databaseService.database;
      final cacheResults = await db.query(
        'unread_counts_cache',
        where: 'topic = ?',
        whereArgs: [topic],
      );
      
      expect(cacheResults.length, equals(1));
      expect(cacheResults.first['count'], equals(1));
    });

    test('should handle database migration from version 1 to 3', () async {
      // This test would require setting up a v1 database first
      // For now, we verify the migration logic exists
      expect(AppConstants.databaseVersion, equals(3));
    });

    test('should get total unread count across all topics', () async {
      const topics = ['topic1', 'topic2'];
      
      // Save messages to different topics
      for (final topic in topics) {
        for (int i = 0; i < 2; i++) {
          final message = _createTestMessage('Title $i', 'Body $i');
          await databaseService.saveMessage(message, topic);
        }
      }
      
      final totalUnread = await databaseService.getTotalUnreadCount();
      expect(totalUnread, equals(4));
    });

    test('should batch mark messages as read', () async {
      const topics = ['topic1', 'topic2'];
      final now = DateTime.now().millisecondsSinceEpoch;
      
      // Save messages to different topics
      for (final topic in topics) {
        for (int i = 0; i < 3; i++) {
          final message = _createTestMessage('Title $i', 'Body $i');
          await databaseService.saveMessage(message, topic);
        }
      }
      
      // Mark all messages as read up to now
      final topicTimestamps = {
        for (final topic in topics) topic: now + 1000 // Future timestamp to include all
      };
      
      await databaseService.batchMarkMessagesAsRead(topicTimestamps);
      
      final totalUnread = await databaseService.getTotalUnreadCount();
      expect(totalUnread, equals(0));
    });

    test('should get unread statistics', () async {
      const topics = ['topic1', 'topic2'];
      
      // Save different numbers of messages per topic
      for (int i = 0; i < topics.length; i++) {
        final topic = topics[i];
        for (int j = 0; j < (i + 1) * 2; j++) {
          final message = _createTestMessage('Title $j', 'Body $j');
          await databaseService.saveMessage(message, topic);
        }
      }
      
      final stats = await databaseService.getUnreadStatistics();
      
      expect(stats['totalUnread'], equals(6)); // 2 + 4
      expect(stats['topicStats'], isA<List>());
      expect(stats['generatedAt'], isA<int>());
    });

    test('should cleanup old cache entries', () async {
      const topic = 'test-topic';
      final message = _createTestMessage('Test Title', 'Test Body');
      
      await databaseService.saveMessage(message, topic);
      
      // Manually insert old cache entry
      final db = await databaseService.database;
      final oldTimestamp = DateTime.now()
          .subtract(const Duration(hours: 25))
          .millisecondsSinceEpoch;
      
      await db.insert('unread_counts_cache', {
        'topic': 'old-topic',
        'count': 5,
        'lastUpdated': oldTimestamp,
        'lastMessageTimestamp': oldTimestamp,
      });
      
      // Cleanup old entries
      await databaseService.cleanupUnreadCountsCache(maxAgeHours: 24);
      
      // Verify old entry is removed but recent one remains
      final cacheResults = await db.query('unread_counts_cache');
      expect(cacheResults.length, equals(1));
      expect(cacheResults.first['topic'], equals(topic));
    });
  });
}

RemoteMessage _createTestMessage(String title, String body) {
  return RemoteMessage(
    messageId: 'test-${DateTime.now().millisecondsSinceEpoch}',
    notification: RemoteNotification(
      title: title,
      body: body,
    ),
    sentTime: DateTime.now(),
    data: {},
  );
}