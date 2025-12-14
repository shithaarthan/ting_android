import 'dart:async';
import 'package:flutter/foundation.dart';
import 'database_service.dart';
import 'storage_service.dart';
import 'error_service.dart';

/// Manages real-time unread count calculations and persistent read state tracking
class UnreadCountManager extends ChangeNotifier {
  final DatabaseService _databaseService;
  final StorageService _storageService;
  final ErrorService _errorService;

  // Internal state
  Map<String, int> _unreadCounts = {};
  final StreamController<Map<String, int>> _unreadCountController = 
      StreamController<Map<String, int>>.broadcast();
  
  // Cache for last read times to avoid frequent storage reads
  final Map<String, int> _lastReadTimeCache = {};
  
  // Timer for periodic refresh
  Timer? _refreshTimer;
  
  UnreadCountManager({
    DatabaseService? databaseService,
    StorageService? storageService,
    ErrorService? errorService,
  }) : _databaseService = databaseService ?? DatabaseService(),
       _storageService = storageService ?? StorageService(),
       _errorService = errorService ?? ErrorService();

  /// Get current unread counts map
  Map<String, int> get unreadCounts => Map.unmodifiable(_unreadCounts);
  
  /// Stream of unread count updates for real-time UI synchronization
  Stream<Map<String, int>> get unreadCountStream => _unreadCountController.stream;
  
  /// Get total unread count across all topics
  int get totalUnreadCount => _unreadCounts.values.fold(0, (sum, count) => sum + count);
  
  /// Get unread count for a specific topic
  int getUnreadCount(String topic) => _unreadCounts[topic] ?? 0;

  /// Initialize the unread count manager
  Future<void> initialize(List<String> topics) async {
    try {
      // Load initial unread counts for all topics
      await _loadUnreadCounts(topics);
      
      // Start periodic refresh timer (every 30 seconds)
      _startPeriodicRefresh();
      
      _errorService.logError(
        ErrorType.unknown,
        'UnreadCountManager initialized successfully',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.unknown,
        'Failed to initialize UnreadCountManager: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  /// Load unread counts for all topics
  Future<void> _loadUnreadCounts(List<String> topics) async {
    try {
      final Map<String, int> newCounts = {};
      
      // Load last read times into cache
      for (final topic in topics) {
        final lastReadTime = await _getLastReadTime(topic);
        _lastReadTimeCache[topic] = lastReadTime;
        
        // Calculate unread count using efficient database query
        final count = await _calculateUnreadCount(topic, lastReadTime);
        newCounts[topic] = count;
      }
      
      _unreadCounts = newCounts;
      _notifyListeners();
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.database,
        'Failed to load unread counts: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  /// Calculate unread count for a topic using efficient database query
  Future<int> _calculateUnreadCount(String topic, int lastReadTime) async {
    try {
      // Use the new optimized unread count method
      return await _databaseService.getUnreadCount(topic);
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.database,
        'Failed to calculate unread count for topic $topic: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      return 0; // Return 0 instead of throwing to avoid breaking UI
    }
  }

  /// Get last read time for a topic (with caching)
  Future<int> _getLastReadTime(String topic) async {
    try {
      // Check cache first
      if (_lastReadTimeCache.containsKey(topic)) {
        return _lastReadTimeCache[topic]!;
      }
      
      // Load from storage if not in cache
      final lastReadTime = await _storageService.getLastReadTime(topic);
      _lastReadTimeCache[topic] = lastReadTime;
      return lastReadTime;
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to get last read time for topic $topic: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      return 0;
    }
  }

  /// Update unread count for a specific topic (called when new messages arrive)
  Future<void> updateUnreadCount(String topic) async {
    try {
      final lastReadTime = await _getLastReadTime(topic);
      final newCount = await _calculateUnreadCount(topic, lastReadTime);
      
      // Only update if count changed to avoid unnecessary notifications
      if (_unreadCounts[topic] != newCount) {
        _unreadCounts[topic] = newCount;
        _notifyListeners();
        
        _errorService.logError(
          ErrorType.unknown,
          'Updated unread count for topic $topic: $newCount',
          logToConsole: false,
        );
      }
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.database,
        'Failed to update unread count for topic $topic: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  /// Mark a topic as read with timestamp-based logic
  Future<void> markAsRead(String topic, {DateTime? readTime}) async {
    try {
      final timestamp = readTime?.millisecondsSinceEpoch ?? 
                       DateTime.now().millisecondsSinceEpoch;
      
      // Update storage with new read time
      await _storageService.setLastReadTime(topic, timestamp);
      
      // Update cache
      _lastReadTimeCache[topic] = timestamp;
      
      // Mark messages as read in the database AND invalidate cache
      await _databaseService.markMessagesAsRead(topic, upToTimestamp: timestamp);
      await _databaseService.invalidateUnreadCache(topic);
      
      // Set unread count to 0 for immediate UI update
      _unreadCounts[topic] = 0;
      _notifyListeners();
      
      _errorService.logError(
        ErrorType.unknown,
        'Marked topic $topic as read at timestamp $timestamp',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to mark topic $topic as read: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  /// Refresh unread counts for all topics
  Future<void> refreshAllCounts() async {
    try {
      final topics = _unreadCounts.keys.toList();
      await _loadUnreadCounts(topics);
      
      _errorService.logError(
        ErrorType.unknown,
        'Refreshed all unread counts',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.database,
        'Failed to refresh all unread counts: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  /// Add a new topic to tracking
  Future<void> addTopic(String topic) async {
    try {
      final lastReadTime = await _getLastReadTime(topic);
      final count = await _calculateUnreadCount(topic, lastReadTime);
      
      _unreadCounts[topic] = count;
      _notifyListeners();
      
      _errorService.logError(
        ErrorType.unknown,
        'Added topic $topic to unread count tracking with count: $count',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.database,
        'Failed to add topic $topic to unread count tracking: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  /// Remove a topic from tracking
  Future<void> removeTopic(String topic) async {
    try {
      _unreadCounts.remove(topic);
      _lastReadTimeCache.remove(topic);
      _notifyListeners();
      
      // Clear the last read time from storage
      await _storageService.setLastReadTime(topic, 0);
      
      _errorService.logError(
        ErrorType.unknown,
        'Removed topic $topic from unread count tracking',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to remove topic $topic from unread count tracking: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  /// Batch update multiple topics (for efficiency)
  Future<void> batchUpdateCounts(List<String> topics) async {
    try {
      bool hasChanges = false;
      
      for (final topic in topics) {
        final lastReadTime = await _getLastReadTime(topic);
        final newCount = await _calculateUnreadCount(topic, lastReadTime);
        
        if (_unreadCounts[topic] != newCount) {
          _unreadCounts[topic] = newCount;
          hasChanges = true;
        }
      }
      
      if (hasChanges) {
        _notifyListeners();
      }
      
      _errorService.logError(
        ErrorType.unknown,
        'Batch updated unread counts for ${topics.length} topics',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.database,
        'Failed to batch update unread counts: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  /// Start periodic refresh timer for background updates
  void _startPeriodicRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => refreshAllCounts(),
    );
  }

  /// Stop periodic refresh timer
  void _stopPeriodicRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
  }

  /// Notify listeners and emit stream event
  void _notifyListeners() {
    notifyListeners();
    _unreadCountController.add(Map.from(_unreadCounts));
  }

  /// Get read state information for a topic
  Future<Map<String, dynamic>> getReadStateInfo(String topic) async {
    try {
      final lastReadTime = await _getLastReadTime(topic);
      final unreadCount = getUnreadCount(topic);
      final totalMessages = await _databaseService.getMessageCount(topic);
      
      return {
        'topic': topic,
        'lastReadTime': lastReadTime,
        'lastReadDate': DateTime.fromMillisecondsSinceEpoch(lastReadTime),
        'unreadCount': unreadCount,
        'totalMessages': totalMessages,
        'readMessages': totalMessages - unreadCount,
      };
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.database,
        'Failed to get read state info for topic $topic: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      return {
        'topic': topic,
        'lastReadTime': 0,
        'lastReadDate': DateTime.fromMillisecondsSinceEpoch(0),
        'unreadCount': 0,
        'totalMessages': 0,
        'readMessages': 0,
      };
    }
  }

  /// Reset all unread counts (mark all as read)
  Future<void> markAllAsRead() async {
    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      
      for (final topic in _unreadCounts.keys) {
        await _storageService.setLastReadTime(topic, timestamp);
        _lastReadTimeCache[topic] = timestamp;
        _unreadCounts[topic] = 0;
      }
      
      _notifyListeners();
      
      _errorService.logError(
        ErrorType.unknown,
        'Marked all topics as read',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to mark all topics as read: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  void dispose() {
    _stopPeriodicRefresh();
    _unreadCountController.close();
    super.dispose();
  }
}