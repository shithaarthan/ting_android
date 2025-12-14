import 'package:firebase_messaging/firebase_messaging.dart';

/// Represents different types of message events for real-time UI updates
enum MessageEventType {
  received,
  saved,
  saveFailed,
  retrySucceeded,
  retryFailed,
}

/// Event model for message persistence operations
class MessageEvent {
  final String topic;
  final RemoteMessage message;
  final DateTime timestamp;
  final MessageEventType type;
  final String? errorMessage;
  final int? retryAttempt;

  const MessageEvent({
    required this.topic,
    required this.message,
    required this.timestamp,
    required this.type,
    this.errorMessage,
    this.retryAttempt,
  });

  /// Creates a received event when a new message arrives
  factory MessageEvent.received(String topic, RemoteMessage message) {
    return MessageEvent(
      topic: topic,
      message: message,
      timestamp: DateTime.now(),
      type: MessageEventType.received,
    );
  }

  /// Creates a saved event when message is successfully persisted
  factory MessageEvent.saved(String topic, RemoteMessage message) {
    return MessageEvent(
      topic: topic,
      message: message,
      timestamp: DateTime.now(),
      type: MessageEventType.saved,
    );
  }

  /// Creates a save failed event when persistence fails
  factory MessageEvent.saveFailed(
    String topic,
    RemoteMessage message,
    String errorMessage,
  ) {
    return MessageEvent(
      topic: topic,
      message: message,
      timestamp: DateTime.now(),
      type: MessageEventType.saveFailed,
      errorMessage: errorMessage,
    );
  }

  /// Creates a retry succeeded event when retry operation succeeds
  factory MessageEvent.retrySucceeded(
    String topic,
    RemoteMessage message,
    int retryAttempt,
  ) {
    return MessageEvent(
      topic: topic,
      message: message,
      timestamp: DateTime.now(),
      type: MessageEventType.retrySucceeded,
      retryAttempt: retryAttempt,
    );
  }

  /// Creates a retry failed event when retry operation fails
  factory MessageEvent.retryFailed(
    String topic,
    RemoteMessage message,
    int retryAttempt,
    String errorMessage,
  ) {
    return MessageEvent(
      topic: topic,
      message: message,
      timestamp: DateTime.now(),
      type: MessageEventType.retryFailed,
      retryAttempt: retryAttempt,
      errorMessage: errorMessage,
    );
  }

  @override
  String toString() {
    return 'MessageEvent(topic: $topic, type: $type, timestamp: $timestamp, '
        'retryAttempt: $retryAttempt, errorMessage: $errorMessage)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MessageEvent &&
        other.topic == topic &&
        other.message.messageId == message.messageId &&
        other.type == type &&
        other.timestamp == timestamp;
  }

  @override
  int get hashCode {
    return Object.hash(
      topic,
      message.messageId,
      type,
      timestamp,
    );
  }
}