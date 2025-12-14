import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../lib/services/database_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  group('Database Basic Functionality', () {
    test('should save and count unread messages correctly', () async {
      final databaseService = DatabaseService();
      
      try {
        const topic = 'basic-test';
        
        // Save a message
        final message = RemoteMessage(
          messageId: 'test-123',
          notification: RemoteNotification(
            title: 'Test Title',
            body: 'Test Body',
          ),
          sentTime: DateTime.now(),
          data: {},
        );
        
        await databaseService.saveMessage(message, topic);
        
        // Check unread count
        final count = await databaseService.getUnreadCount(topic);
        print('Unread count after save: $count');
        
        // Verify message was saved with correct read state
        final db = await databaseService.database;
        final messages = await db.query('messages', where: 'topic = ?', whereArgs: [topic]);
        print('Messages in database: ${messages.length}');
        
        for (final msg in messages) {
          print('Message: ${msg['title']}, isRead: ${msg['isRead']}');
        }
        
        expect(count, greaterThan(0));
        
        // Mark as read
        await databaseService.markAllMessagesAsRead(topic);
        
        final countAfterRead = await databaseService.getUnreadCount(topic);
        print('Unread count after marking as read: $countAfterRead');
        
        expect(countAfterRead, equals(0));
        
      } finally {
        await databaseService.closeDatabase();
      }
    });
  });
}