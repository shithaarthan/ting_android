import 'dart:async';
import 'dart:math';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../models/message_event.dart';
import 'database_service.dart';
import 'error_service.dart';

/// Manages real-time message persistence with retry mechanism and data integrity validation
class MessagePersistenceManager {
  static final MessagePersistenceManager _instance = MessagePersistenceManager._internal();
  factory MessagePersistenceManager() => _instance;
  MessagePersistenceManager._internal();

  final DatabaseService _databaseService = DatabaseService();
  final ErrorService _errorService = ErrorService();
  
  // Stream controller for real-time message events
  final StreamController<MessageEvent> _messageStreamController = 
      StreamController<MessageEvent>.broadcast();
  
  // Queue for failed messages that need retry
  final List<_PendingMessage> _retryQueue = [];
  
  // Timer for retry operations
  Timer? _retryTimer;
  
  // Configuration constants
  static const int _maxRetryAttempts = 5;
  static const int _baseRetryDelayMs = 1000; // 1 second
  static const int _maxRetryDelayMs = 30000; // 30 seconds
  static const Duration _retryCheckInterval = Duration(seconds: 5);

  /// Stream of message events for real-time UI updates
  Stream<MessageEvent> get messageEvents => _messageStreamController.stream;

  /// Initializes the persistence manager and starts retry timer
  void initialize() {
    _startRetryTimer();
    _errorService.logError(
      ErrorType.unknown,
      'MessagePersistenceManager initialized',
      logToConsole: false,
    );
  }

  /// Saves a message immediately with data integrity validation
  Future<void> saveMessageImmediate(RemoteMessage message, String topic) async {
    // Emit received event
    final receivedEvent = MessageEvent.received(topic, message);
    _messageStreamController.add(receivedEvent);

    try {
      // Validate message data integrity
      _validateMessageData(message, topic);
      
      // Attempt immediate save
      await _databaseService.saveMessage(message, topic);
      
      // Emit success event
      final savedEvent = MessageEvent.saved(topic, message);
      _messageStreamController.add(savedEvent);
      
      _errorService.logError(
        ErrorType.unknown,
        'Message saved immediately for topic: $topic, messageId: ${message.messageId}',
        logToConsole: false,
      );
      
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.database,
        'Failed to save message immediately for topic: $topic, messageId: ${message.messageId}',
        originalError: e,
        stackTrace: stackTrace,
      );
      
      // Add to retry queue
      _addToRetryQueue(message, topic, e.toString());
      
      // Emit failure event
      final failedEvent = MessageEvent.saveFailed(topic, message, e.toString());
      _messageStreamController.add(failedEvent);
    }
  }

  /// Validates message data integrity before saving
  void _validateMessageData(RemoteMessage message, String topic) {
    if (topic.trim().isEmpty) {
      throw ArgumentError('Topic cannot be empty');
    }
    
    if (message.messageId == null || message.messageId!.trim().isEmpty) {
      throw ArgumentError('Message ID cannot be null or empty');
    }
    
    // Validate notification content
    if (message.notification == null) {
      throw ArgumentError('Message notification cannot be null');
    }
    
    final title = message.notification?.title;
    final body = message.notification?.body;
    
    if ((title == null || title.trim().isEmpty) && 
        (body == null || body.trim().isEmpty)) {
      throw ArgumentError('Message must have either title or body');
    }
    
    // Validate timestamp
    if (message.sentTime == null) {
      _errorService.logError(
        ErrorType.validation,
        'Message sentTime is null, using current time for messageId: ${message.messageId}',
        logToConsole: false,
      );
    }
  }

  /// Adds a failed message to the retry queue
  void _addToRetryQueue(RemoteMessage message, String topic, String errorMessage) {
    final pendingMessage = _PendingMessage(
      message: message,
      topic: topic,
      errorMessage: errorMessage,
      retryAttempt: 0,
      nextRetryTime: DateTime.now().add(Duration(milliseconds: _baseRetryDelayMs)),
    );
    
    _retryQueue.add(pendingMessage);
    
    _errorService.logError(
      ErrorType.database,
      'Added message to retry queue: topic=$topic, messageId=${message.messageId}, queueSize=${_retryQueue.length}',
      logToConsole: false,
    );
  }

  /// Starts the retry timer for processing failed messages
  void _startRetryTimer() {
    _retryTimer?.cancel();
    _retryTimer = Timer.periodic(_retryCheckInterval, (_) {
      _processRetryQueue();
    });
  }

  /// Processes the retry queue with exponential backoff
  Future<void> _processRetryQueue() async {
    if (_retryQueue.isEmpty) return;
    
    final now = DateTime.now();
    final messagesToRetry = _retryQueue
        .where((msg) => now.isAfter(msg.nextRetryTime))
        .toList();
    
    for (final pendingMessage in messagesToRetry) {
      await _retryMessage(pendingMessage);
    }
  }

  /// Retries saving a failed message with exponential backoff
  Future<void> _retryMessage(_PendingMessage pendingMessage) async {
    try {
      // Validate data integrity again
      _validateMessageData(pendingMessage.message, pendingMessage.topic);
      
      // Attempt to save
      await _databaseService.saveMessage(pendingMessage.message, pendingMessage.topic);
      
      // Success - remove from retry queue
      _retryQueue.remove(pendingMessage);
      
      // Emit retry success event
      final retrySuccessEvent = MessageEvent.retrySucceeded(
        pendingMessage.topic,
        pendingMessage.message,
        pendingMessage.retryAttempt + 1,
      );
      _messageStreamController.add(retrySuccessEvent);
      
      _errorService.logError(
        ErrorType.unknown,
        'Message retry succeeded: topic=${pendingMessage.topic}, '
        'messageId=${pendingMessage.message.messageId}, '
        'attempt=${pendingMessage.retryAttempt + 1}',
        logToConsole: false,
      );
      
    } catch (e, stackTrace) {
      pendingMessage.retryAttempt++;
      
      if (pendingMessage.retryAttempt >= _maxRetryAttempts) {
        // Max retries exceeded - remove from queue and log error
        _retryQueue.remove(pendingMessage);
        
        _errorService.logError(
          ErrorType.database,
          'Message retry failed permanently: topic=${pendingMessage.topic}, '
          'messageId=${pendingMessage.message.messageId}, '
          'maxAttempts=$_maxRetryAttempts',
          originalError: e,
          stackTrace: stackTrace,
        );
        
        // Emit final failure event
        final retryFailedEvent = MessageEvent.retryFailed(
          pendingMessage.topic,
          pendingMessage.message,
          pendingMessage.retryAttempt,
          e.toString(),
        );
        _messageStreamController.add(retryFailedEvent);
        
      } else {
        // Calculate next retry time with exponential backoff
        final delayMs = min(
          _baseRetryDelayMs * pow(2, pendingMessage.retryAttempt).toInt(),
          _maxRetryDelayMs,
        );
        
        pendingMessage.nextRetryTime = DateTime.now().add(Duration(milliseconds: delayMs));
        pendingMessage.errorMessage = e.toString();
        
        _errorService.logError(
          ErrorType.database,
          'Message retry failed: topic=${pendingMessage.topic}, '
          'messageId=${pendingMessage.message.messageId}, '
          'attempt=${pendingMessage.retryAttempt}, '
          'nextRetry=${pendingMessage.nextRetryTime}',
          originalError: e,
          stackTrace: stackTrace,
        );
      }
    }
  }

  /// Manually triggers retry for all failed messages
  Future<void> retryFailedSaves() async {
    if (_retryQueue.isEmpty) {
      _errorService.logError(
        ErrorType.unknown,
        'No failed messages to retry',
        logToConsole: false,
      );
      return;
    }
    
    _errorService.logError(
      ErrorType.unknown,
      'Manually triggering retry for ${_retryQueue.length} failed messages',
      logToConsole: false,
    );
    
    // Reset retry times to trigger immediate retry
    for (final pendingMessage in _retryQueue) {
      pendingMessage.nextRetryTime = DateTime.now();
    }
    
    await _processRetryQueue();
  }

  /// Gets the current retry queue status
  Map<String, dynamic> getRetryQueueStatus() {
    final queueByTopic = <String, int>{};
    for (final msg in _retryQueue) {
      queueByTopic[msg.topic] = (queueByTopic[msg.topic] ?? 0) + 1;
    }
    
    return {
      'totalPending': _retryQueue.length,
      'byTopic': queueByTopic,
      'oldestPending': _retryQueue.isNotEmpty 
          ? _retryQueue.map((m) => m.nextRetryTime).reduce((a, b) => a.isBefore(b) ? a : b)
          : null,
    };
  }

  /// Clears all pending retry messages (use with caution)
  void clearRetryQueue() {
    final clearedCount = _retryQueue.length;
    _retryQueue.clear();
    
    _errorService.logError(
      ErrorType.unknown,
      'Cleared retry queue: $clearedCount messages removed',
      logToConsole: false,
    );
  }

  /// Disposes resources and stops retry timer
  void dispose() {
    _retryTimer?.cancel();
    _retryTimer = null;
    _messageStreamController.close();
    
    _errorService.logError(
      ErrorType.unknown,
      'MessagePersistenceManager disposed',
      logToConsole: false,
    );
  }
}

/// Internal class to track pending messages for retry
class _PendingMessage {
  final RemoteMessage message;
  final String topic;
  String errorMessage;
  int retryAttempt;
  DateTime nextRetryTime;

  _PendingMessage({
    required this.message,
    required this.topic,
    required this.errorMessage,
    required this.retryAttempt,
    required this.nextRetryTime,
  });

  @override
  String toString() {
    return '_PendingMessage(topic: $topic, messageId: ${message.messageId}, '
        'retryAttempt: $retryAttempt, nextRetryTime: $nextRetryTime)';
  }
}