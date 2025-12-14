import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'error_service.dart';
import '../constants/app_constants.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  static Database? _database;
  final ErrorService _errorService = ErrorService();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    try {
      String path = join(await getDatabasesPath(), AppConstants.databaseName);
      
      final database = await openDatabase(
        path,
        version: AppConstants.databaseVersion,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
      
      // Create indexes for better performance
      await _createIndexes(database);
      
      return database;
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to initialize database',
      );
      _errorService.logError(
        ErrorType.database,
        'Failed to initialize database: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    try {
      await db.execute('''
        CREATE TABLE messages(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          topic TEXT NOT NULL,
          title TEXT NOT NULL,
          body TEXT NOT NULL,
          timestamp INTEGER NOT NULL,
          messageId TEXT UNIQUE,
          data TEXT,
          isRead INTEGER DEFAULT 0,
          readTimestamp INTEGER
        )
      ''');
      
      await db.execute('''
        CREATE TABLE message_metadata(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          topic TEXT NOT NULL,
          lastReadTime INTEGER NOT NULL,
          totalMessages INTEGER DEFAULT 0,
          unreadCount INTEGER DEFAULT 0,
          createdAt INTEGER NOT NULL,
          updatedAt INTEGER NOT NULL,
          UNIQUE(topic)
        )
      ''');

      await db.execute('''
        CREATE TABLE unread_counts_cache(
          topic TEXT PRIMARY KEY,
          count INTEGER NOT NULL DEFAULT 0,
          lastUpdated INTEGER NOT NULL,
          lastMessageTimestamp INTEGER
        )
      ''');
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to create database tables',
      );
      rethrow;
    }
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    try {
      if (oldVersion < 2) {
        // Add indexes for performance
        await _createIndexes(db);
      }
      
      if (oldVersion < 3) {
        // Add new columns for unread tracking
        await db.execute('ALTER TABLE messages ADD COLUMN isRead INTEGER DEFAULT 0');
        await db.execute('ALTER TABLE messages ADD COLUMN readTimestamp INTEGER');
        
        // Update message_metadata table structure
        await db.execute('ALTER TABLE message_metadata ADD COLUMN totalMessages INTEGER DEFAULT 0');
        await db.execute('ALTER TABLE message_metadata ADD COLUMN unreadCount INTEGER DEFAULT 0');
        
        // Create new unread_counts_cache table
        await db.execute('''
          CREATE TABLE IF NOT EXISTS unread_counts_cache(
            topic TEXT PRIMARY KEY,
            count INTEGER NOT NULL DEFAULT 0,
            lastUpdated INTEGER NOT NULL,
            lastMessageTimestamp INTEGER
          )
        ''');
        
        // Migrate existing data - mark all existing messages as unread
        await db.execute('UPDATE messages SET isRead = 0 WHERE isRead IS NULL');
        
        // Initialize unread counts for existing topics
        await _initializeUnreadCounts(db);
        
        // Create new indexes for unread tracking
        await _createUnreadTrackingIndexes(db);
      }
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to upgrade database from version $oldVersion to $newVersion',
      );
    }
  }

  Future<void> _createIndexes(Database db) async {
    try {
      await db.execute('CREATE INDEX IF NOT EXISTS idx_messages_topic ON messages(topic)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_messages_timestamp ON messages(timestamp)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_messages_topic_timestamp ON messages(topic, timestamp)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_messages_messageId ON messages(messageId)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_message_metadata_topic ON message_metadata(topic)');
      
      // Create unread tracking indexes
      await _createUnreadTrackingIndexes(db);
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to create database indexes',
      );
    }
  }

  Future<void> _createUnreadTrackingIndexes(Database db) async {
    try {
      // Optimized indexes for unread count queries
      await db.execute('CREATE INDEX IF NOT EXISTS idx_messages_topic_isread ON messages(topic, isRead)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_messages_topic_isread_timestamp ON messages(topic, isRead, timestamp)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_messages_isread_timestamp ON messages(isRead, timestamp)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_messages_readtimestamp ON messages(readTimestamp)');
      
      // Index for unread counts cache
      await db.execute('CREATE INDEX IF NOT EXISTS idx_unread_cache_lastupdated ON unread_counts_cache(lastUpdated)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_unread_cache_lastmessage ON unread_counts_cache(lastMessageTimestamp)');
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to create unread tracking indexes',
      );
    }
  }

  Future<void> _initializeUnreadCounts(Database db) async {
    try {
      // Get all unique topics
      final topicsResult = await db.rawQuery('SELECT DISTINCT topic FROM messages');
      
      for (final row in topicsResult) {
        final topic = row['topic'] as String;
        
        // Count total and unread messages for each topic
        final totalResult = await db.rawQuery(
          'SELECT COUNT(*) as total FROM messages WHERE topic = ?',
          [topic],
        );
        final total = totalResult.first['total'] as int? ?? 0;
        
        final unreadResult = await db.rawQuery(
          'SELECT COUNT(*) as unread FROM messages WHERE topic = ? AND isRead = 0',
          [topic],
        );
        final unread = unreadResult.first['unread'] as int? ?? 0;
        
        // Update message_metadata
        final now = DateTime.now().millisecondsSinceEpoch;
        await db.insert(
          'message_metadata',
          {
            'topic': topic,
            'lastReadTime': 0, // Default to 0 for existing topics
            'totalMessages': total,
            'unreadCount': unread,
            'createdAt': now,
            'updatedAt': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        
        // Initialize unread counts cache
        final latestMessageResult = await db.rawQuery(
          'SELECT MAX(timestamp) as latest FROM messages WHERE topic = ?',
          [topic],
        );
        final latestTimestamp = latestMessageResult.first['latest'] as int?;
        
        await db.insert(
          'unread_counts_cache',
          {
            'topic': topic,
            'count': unread,
            'lastUpdated': now,
            'lastMessageTimestamp': latestTimestamp,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to initialize unread counts during migration',
      );
    }
  }

  Future<void> saveMessage(RemoteMessage message, String topic) async {
    try {
      final db = await database;
      final timestamp = message.sentTime?.millisecondsSinceEpoch ?? 
                       DateTime.now().millisecondsSinceEpoch;
      
      final messageData = {
        'topic': topic,
        'title': message.notification?.title ?? 'Unknown',
        'body': message.notification?.body ?? '',
        'timestamp': timestamp,
        'messageId': message.messageId,
        'data': message.data.isNotEmpty ? message.data.toString() : null,
        'isRead': 0, // New messages are unread by default
        'readTimestamp': null,
      };
      
      await db.insert(
        'messages',
        messageData,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      
      // Update unread count cache
      await _updateUnreadCountCache(db, topic, timestamp);
      
      _errorService.logError(
        ErrorType.unknown,
        'Message saved successfully for topic: $topic',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to save message for topic: $topic',
      );
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> getMessages(
    String topic, {
    int? limit,
    int? offset,
  }) async {
    try {
      final db = await database;
      
      final whereClause = 'topic = ?';
      final whereArgs = [topic];
      
      var query = db.query(
        'messages',
        where: whereClause,
        whereArgs: whereArgs,
        orderBy: 'timestamp DESC',
      );
      
      if (limit != null) {
        query = db.query(
          'messages',
          where: whereClause,
          whereArgs: whereArgs,
          orderBy: 'timestamp DESC',
          limit: limit,
          offset: offset,
        );
      }
      
      final results = await query;
      return results.reversed.toList(); // Reverse to get chronological order
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to get messages for topic: $topic',
      );
      rethrow;
    }
  }

  /// Get unread count using optimized query with isRead flag
  Future<int> getUnreadCount(String topic) async {
    try {
      final db = await database;
      
      // First try to get from cache if it's recent
      final cacheResult = await db.query(
        'unread_counts_cache',
        where: 'topic = ?',
        whereArgs: [topic],
      );
      
      if (cacheResult.isNotEmpty) {
        final cache = cacheResult.first;
        final lastUpdated = cache['lastUpdated'] as int;
        final now = DateTime.now().millisecondsSinceEpoch;
        
        // Use cache if it's less than 30 seconds old
        if (now - lastUpdated < 30000) {
          return cache['count'] as int? ?? 0;
        }
      }
      
      // Calculate fresh count using optimized query
      final result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM messages WHERE topic = ? AND isRead = 0',
        [topic],
      );
      
      final count = result.first['count'] as int? ?? 0;
      
      // Update cache
      await _updateUnreadCountCacheValue(db, topic, count);
      
      return count;
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to get unread count for topic: $topic',
      );
      return 0; // Return 0 instead of throwing to avoid breaking UI
    }
  }

  /// Legacy method for backward compatibility
  Future<int> getUnreadCountByTime(String topic, int lastReadTime) async {
    try {
      final db = await database;
      final result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM messages WHERE topic = ? AND timestamp > ? AND isRead = 0',
        [topic, lastReadTime],
      );
      return result.first['count'] as int? ?? 0;
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to get unread count by time for topic: $topic',
      );
      return 0;
    }
  }

  Future<void> deleteOldMessages(int daysToKeep) async {
    try {
      final db = await database;
      final cutoff = DateTime.now()
          .subtract(Duration(days: daysToKeep))
          .millisecondsSinceEpoch;
      
      await db.delete(
        'messages',
        where: 'timestamp < ?',
        whereArgs: [cutoff],
      );
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to delete old messages',
      );
    }
  }

  Future<void> clearAllMessages() async {
    try {
      final db = await database;
      await db.delete('messages');
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to clear all messages',
      );
      rethrow;
    }
  }

  /// Delete all messages for a specific topic
  Future<void> deleteMessages(String topic) async {
    try {
      final db = await database;
      await db.delete(
        'messages',
        where: 'topic = ?',
        whereArgs: [topic],
      );
      
      // Also clear unread count cache for this topic
      await db.delete(
        'unread_counts_cache',
        where: 'topic = ?',
        whereArgs: [topic],
      );
      
      // Update message metadata
      await db.delete(
        'message_metadata',
        where: 'topic = ?',
        whereArgs: [topic],
      );
      
      _errorService.logError(
        ErrorType.unknown,
        'Deleted all messages for topic: $topic',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to delete messages for topic: $topic',
      );
      rethrow;
    }
  }

  Future<void> closeDatabase() async {
    try {
      await _database?.close();
      _database = null;
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to close database',
      );
    }
  }

  Future<int> getMessageCount(String topic) async {
    try {
      final db = await database;
      final result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM messages WHERE topic = ?',
        [topic],
      );
      return result.first['count'] as int? ?? 0;
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to get message count for topic: $topic',
      );
      return 0;
    }
  }

  /// Batch save multiple messages for efficiency with unread tracking
  Future<void> batchSaveMessages(List<RemoteMessage> messages, String topic) async {
    try {
      final db = await database;
      final batch = db.batch();
      final now = DateTime.now().millisecondsSinceEpoch;
      int latestTimestamp = 0;
      
      for (final message in messages) {
        final timestamp = message.sentTime?.millisecondsSinceEpoch ?? now;
        if (timestamp > latestTimestamp) {
          latestTimestamp = timestamp;
        }
        
        final messageData = {
          'topic': topic,
          'title': message.notification?.title ?? 'Unknown',
          'body': message.notification?.body ?? '',
          'timestamp': timestamp,
          'messageId': message.messageId,
          'data': message.data.isNotEmpty ? message.data.toString() : null,
          'isRead': 0, // New messages are unread by default
          'readTimestamp': null,
        };
        
        batch.insert(
          'messages',
          messageData,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      
      await batch.commit(noResult: true);
      
      // Update unread count cache for the topic
      if (messages.isNotEmpty) {
        await _updateUnreadCountCache(db, topic, latestTimestamp);
      }
      
      _errorService.logError(
        ErrorType.unknown,
        'Batch saved ${messages.length} messages successfully for topic: $topic',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to batch save messages for topic: $topic',
      );
      rethrow;
    }
  }

  /// Batch save multiple messages from different topics
  Future<void> batchSaveMessagesMultiTopic(List<Map<String, dynamic>> messageDataList) async {
    try {
      final db = await database;
      final batch = db.batch();
      final Map<String, int> topicLatestTimestamps = {};
      
      for (final messageData in messageDataList) {
        // Ensure unread tracking fields are set
        final enhancedData = Map<String, dynamic>.from(messageData);
        enhancedData['isRead'] ??= 0;
        enhancedData['readTimestamp'] ??= null;
        
        batch.insert(
          'messages',
          enhancedData,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        
        // Track latest timestamp per topic
        final topic = enhancedData['topic'] as String;
        final timestamp = enhancedData['timestamp'] as int;
        if (!topicLatestTimestamps.containsKey(topic) || 
            timestamp > topicLatestTimestamps[topic]!) {
          topicLatestTimestamps[topic] = timestamp;
        }
      }
      
      await batch.commit(noResult: true);
      
      // Update unread count cache for all affected topics
      for (final entry in topicLatestTimestamps.entries) {
        await _updateUnreadCountCache(db, entry.key, entry.value);
      }
      
      _errorService.logError(
        ErrorType.unknown,
        'Batch saved ${messageDataList.length} messages successfully across ${topicLatestTimestamps.length} topics',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to batch save messages across multiple topics',
      );
      rethrow;
    }
  }

  /// Get unread counts for multiple topics efficiently using optimized queries
  Future<Map<String, int>> getBatchUnreadCounts(List<String> topics) async {
    try {
      final db = await database;
      final Map<String, int> counts = {};
      
      if (topics.isEmpty) return counts;
      
      // Try to get from cache first
      final placeholders = topics.map((_) => '?').join(',');
      final cacheResults = await db.rawQuery(
        'SELECT topic, count, lastUpdated FROM unread_counts_cache WHERE topic IN ($placeholders)',
        topics,
      );
      
      final now = DateTime.now().millisecondsSinceEpoch;
      final List<String> topicsToRefresh = [];
      
      // Initialize all topics with 0
      for (final topic in topics) {
        counts[topic] = 0;
      }
      
      // Check cache results
      for (final row in cacheResults) {
        final topic = row['topic'] as String;
        final lastUpdated = row['lastUpdated'] as int;
        
        // Use cache if it's less than 30 seconds old
        if (now - lastUpdated < 30000) {
          counts[topic] = row['count'] as int? ?? 0;
        } else {
          topicsToRefresh.add(topic);
        }
      }
      
      // Find topics not in cache
      for (final topic in topics) {
        if (!cacheResults.any((row) => row['topic'] == topic)) {
          topicsToRefresh.add(topic);
        }
      }
      
      // Refresh stale or missing topics
      if (topicsToRefresh.isNotEmpty) {
        final refreshPlaceholders = topicsToRefresh.map((_) => '?').join(',');
        final freshResults = await db.rawQuery(
          'SELECT topic, COUNT(*) as count FROM messages WHERE topic IN ($refreshPlaceholders) AND isRead = 0 GROUP BY topic',
          topicsToRefresh,
        );
        
        // Update counts and cache
        for (final row in freshResults) {
          final topic = row['topic'] as String;
          final count = row['count'] as int? ?? 0;
          counts[topic] = count;
          await _updateUnreadCountCacheValue(db, topic, count);
        }
      }
      
      return counts;
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to get batch unread counts',
      );
      // Return empty map instead of throwing to avoid breaking UI
      return {};
    }
  }

  /// Legacy method for backward compatibility
  Future<Map<String, int>> getBatchUnreadCountsByTime(
    Map<String, int> topicLastReadTimes,
  ) async {
    try {
      final db = await database;
      final Map<String, int> counts = {};
      
      // Build a single query for all topics for better performance
      if (topicLastReadTimes.isNotEmpty) {
        final cases = topicLastReadTimes.entries.map((entry) {
          return "WHEN topic = '${entry.key}' AND timestamp > ${entry.value} AND isRead = 0 THEN 1";
        }).join(' ');
        
        final topics = topicLastReadTimes.keys.map((t) => "'$t'").join(',');
        
        final query = '''
          SELECT topic, 
                 SUM(CASE $cases ELSE 0 END) as unread_count
          FROM messages 
          WHERE topic IN ($topics)
          GROUP BY topic
        ''';
        
        final results = await db.rawQuery(query);
        
        // Initialize all topics with 0 count
        for (final topic in topicLastReadTimes.keys) {
          counts[topic] = 0;
        }
        
        // Update with actual counts from query
        for (final row in results) {
          final topic = row['topic'] as String;
          final count = row['unread_count'] as int? ?? 0;
          counts[topic] = count;
        }
      }
      
      return counts;
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to get batch unread counts by time',
      );
      // Return empty map instead of throwing to avoid breaking UI
      return {};
    }
  }

  /// Get latest message timestamp for a topic
  Future<int?> getLatestMessageTimestamp(String topic) async {
    try {
      final db = await database;
      final result = await db.rawQuery(
        'SELECT MAX(timestamp) as latest FROM messages WHERE topic = ?',
        [topic],
      );
      
      final latest = result.first['latest'];
      return latest != null ? latest as int : null;
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to get latest message timestamp for topic: $topic',
      );
      return null;
    }
  }

  /// Update or insert message metadata for read state tracking
  Future<void> updateMessageMetadata(String topic, int lastReadTime) async {
    try {
      final db = await database;
      final now = DateTime.now().millisecondsSinceEpoch;
      
      await db.insert(
        'message_metadata',
        {
          'topic': topic,
          'lastReadTime': lastReadTime,
          'createdAt': now,
          'updatedAt': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to update message metadata for topic: $topic',
      );
    }
  }

  /// Get message metadata for read state tracking
  Future<Map<String, dynamic>?> getMessageMetadata(String topic) async {
    try {
      final db = await database;
      final results = await db.query(
        'message_metadata',
        where: 'topic = ?',
        whereArgs: [topic],
      );
      
      return results.isNotEmpty ? results.first : null;
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to get message metadata for topic: $topic',
      );
      return null;
    }
  }

  /// Mark messages as read for a topic up to a specific timestamp
  Future<void> markMessagesAsRead(String topic, {int? upToTimestamp}) async {
    try {
      final db = await database;
      final now = DateTime.now().millisecondsSinceEpoch;
      
      String whereClause = 'topic = ? AND isRead = 0';
      List<dynamic> whereArgs = [topic];
      
      if (upToTimestamp != null) {
        whereClause += ' AND timestamp <= ?';
        whereArgs.add(upToTimestamp);
      }
      
      await db.update(
        'messages',
        {
          'isRead': 1,
          'readTimestamp': now,
        },
        where: whereClause,
        whereArgs: whereArgs,
      );
      
      // Update unread count cache
      await _refreshUnreadCountCache(db, topic);
      
      // Update message metadata
      await updateMessageMetadata(topic, upToTimestamp ?? now);
      
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to mark messages as read for topic: $topic',
      );
    }
  }

  /// Mark all messages as read for a topic
  Future<void> markAllMessagesAsRead(String topic) async {
    await markMessagesAsRead(topic);
  }

  /// Get total unread count across all topics
  Future<int> getTotalUnreadCount() async {
    try {
      final db = await database;
      final result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM messages WHERE isRead = 0',
      );
      return result.first['count'] as int? ?? 0;
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to get total unread count',
      );
      return 0;
    }
  }

  /// Batch mark messages as read for multiple topics
  Future<void> batchMarkMessagesAsRead(Map<String, int> topicTimestamps) async {
    try {
      final db = await database;
      final batch = db.batch();
      final now = DateTime.now().millisecondsSinceEpoch;
      
      for (final entry in topicTimestamps.entries) {
        final topic = entry.key;
        final timestamp = entry.value;
        
        batch.update(
          'messages',
          {
            'isRead': 1,
            'readTimestamp': now,
          },
          where: 'topic = ? AND timestamp <= ? AND isRead = 0',
          whereArgs: [topic, timestamp],
        );
      }
      
      await batch.commit(noResult: true);
      
      // Refresh cache for all affected topics
      for (final topic in topicTimestamps.keys) {
        await _refreshUnreadCountCache(db, topic);
      }
      
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to batch mark messages as read',
      );
    }
  }

  /// Helper method to update unread count cache when new message arrives
  Future<void> _updateUnreadCountCache(Database db, String topic, int messageTimestamp) async {
    try {
      final now = DateTime.now().millisecondsSinceEpoch;
      
      // Get current count
      final countResult = await db.rawQuery(
        'SELECT COUNT(*) as count FROM messages WHERE topic = ? AND isRead = 0',
        [topic],
      );
      final count = countResult.first['count'] as int? ?? 0;
      
      await db.insert(
        'unread_counts_cache',
        {
          'topic': topic,
          'count': count,
          'lastUpdated': now,
          'lastMessageTimestamp': messageTimestamp,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to update unread count cache for topic: $topic',
      );
    }
  }

  /// Helper method to update unread count cache with specific count value
  Future<void> _updateUnreadCountCacheValue(Database db, String topic, int count) async {
    try {
      final now = DateTime.now().millisecondsSinceEpoch;
      
      // Get latest message timestamp for this topic
      final timestampResult = await db.rawQuery(
        'SELECT MAX(timestamp) as latest FROM messages WHERE topic = ?',
        [topic],
      );
      final latestTimestamp = timestampResult.first['latest'] as int?;
      
      await db.insert(
        'unread_counts_cache',
        {
          'topic': topic,
          'count': count,
          'lastUpdated': now,
          'lastMessageTimestamp': latestTimestamp,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to update unread count cache value for topic: $topic',
      );
    }
  }

  /// Helper method to refresh unread count cache for a topic
  Future<void> _refreshUnreadCountCache(Database db, String topic) async {
    try {
      final countResult = await db.rawQuery(
        'SELECT COUNT(*) as count FROM messages WHERE topic = ? AND isRead = 0',
        [topic],
      );
      final count = countResult.first['count'] as int? ?? 0;
      
      await _updateUnreadCountCacheValue(db, topic, count);
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to refresh unread count cache for topic: $topic',
      );
    }
  }

  /// Clean up old cache entries (call periodically)
  Future<void> cleanupUnreadCountsCache({int maxAgeHours = 24}) async {
    try {
      final db = await database;
      final cutoff = DateTime.now()
          .subtract(Duration(hours: maxAgeHours))
          .millisecondsSinceEpoch;
      
      await db.delete(
        'unread_counts_cache',
        where: 'lastUpdated < ?',
        whereArgs: [cutoff],
      );
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to cleanup unread counts cache',
      );
    }
  }

  /// Get unread message statistics for analytics
  Future<Map<String, dynamic>> getUnreadStatistics() async {
    try {
      final db = await database;
      
      final totalUnreadResult = await db.rawQuery(
        'SELECT COUNT(*) as total FROM messages WHERE isRead = 0',
      );
      
      final topicStatsResult = await db.rawQuery('''
        SELECT 
          topic,
          COUNT(*) as unread_count,
          MIN(timestamp) as oldest_unread,
          MAX(timestamp) as newest_unread
        FROM messages 
        WHERE isRead = 0 
        GROUP BY topic
        ORDER BY unread_count DESC
      ''');
      
      return {
        'totalUnread': totalUnreadResult.first['total'] as int? ?? 0,
        'topicStats': topicStatsResult,
        'generatedAt': DateTime.now().millisecondsSinceEpoch,
      };
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to get unread statistics',
      );
      return {
        'totalUnread': 0,
        'topicStats': <Map<String, dynamic>>[],
        'generatedAt': DateTime.now().millisecondsSinceEpoch,
      };
    }
  }

  /// Public method to invalidate unread count cache for a topic (set to 0)
  Future<void> invalidateUnreadCache(String topic) async {
    try {
      final db = await database;
      final now = DateTime.now().millisecondsSinceEpoch;
      
      await db.insert(
        'unread_counts_cache',
        {
          'topic': topic,
          'count': 0,
          'lastUpdated': now,
          'lastMessageTimestamp': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      
      _errorService.logError(
        ErrorType.unknown,
        'Invalidated unread cache for topic: $topic',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to invalidate unread cache for topic: $topic',
      );
    }
  }

  /// Public method to force refresh unread count cache for a topic
  Future<int> forceRefreshUnreadCount(String topic) async {
    try {
      final db = await database;
      await _refreshUnreadCountCache(db, topic);
      
      // Return the fresh count
      final result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM messages WHERE topic = ? AND isRead = 0',
        [topic],
      );
      return result.first['count'] as int? ?? 0;
    } catch (e, stackTrace) {
      _errorService.logDatabaseError(
        e as DatabaseException,
        context: 'Failed to force refresh unread count for topic: $topic',
      );
      return 0;
    }
  }
}
