import 'package:flutter_test/flutter_test.dart';
import '../../lib/services/unread_count_manager.dart';

void main() {
  group('UnreadCountManager', () {
    late UnreadCountManager unreadCountManager;

    setUp(() {
      unreadCountManager = UnreadCountManager();
    });

    tearDown(() {
      unreadCountManager.dispose();
    });

    group('basic functionality', () {
      test('should return 0 for unknown topic', () {
        expect(unreadCountManager.getUnreadCount('unknown'), equals(0));
      });

      test('should calculate total unread count correctly with empty state', () {
        // Act & Assert - with no topics initialized, total should be 0
        expect(unreadCountManager.totalUnreadCount, equals(0));
      });

      test('should provide broadcast stream for unread counts', () {
        expect(unreadCountManager.unreadCountStream.isBroadcast, isTrue);
      });

      test('should have empty unread counts initially', () {
        expect(unreadCountManager.unreadCounts, isEmpty);
      });
    });

    group('stream management', () {
      test('should provide valid stream before dispose', () {
        // Act & Assert - stream should be available
        expect(unreadCountManager.unreadCountStream, isNotNull);
        expect(unreadCountManager.unreadCountStream.isBroadcast, isTrue);
      });
    });
  });
}