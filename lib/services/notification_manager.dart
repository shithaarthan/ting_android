import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../constants/app_constants.dart';
import 'error_service.dart';

/// Smart notification management system that handles app lifecycle state detection
/// and prevents notifications when app is in foreground
class NotificationManager {
  static final NotificationManager _instance = NotificationManager._internal();
  factory NotificationManager() => _instance;
  NotificationManager._internal();

  final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();
  final ErrorService _errorService = ErrorService();
  
  AppLifecycleState _currentState = AppLifecycleState.resumed;
  bool _isInitialized = false;
  
  // Stream controller for deep linking navigation
  final StreamController<String> _navigationController = StreamController<String>.broadcast();
  
  /// Stream for handling deep link navigation events
  Stream<String> get navigationStream => _navigationController.stream;
  
  /// Current app lifecycle state
  AppLifecycleState get currentState => _currentState;
  
  /// Initialize the notification manager
  Future<void> initialize() async {
    if (_isInitialized) return;
    
    try {
      // Initialize local notifications with enhanced settings
      const AndroidInitializationSettings androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      
      const InitializationSettings initSettings = InitializationSettings(
        android: androidSettings,
      );
      
      await _notifications.initialize(
        initSettings,
        onDidReceiveNotificationResponse: _handleNotificationTap,
      );
      
      // Create notification channel for Android
      await _createNotificationChannel();
      
      _isInitialized = true;
      
      _errorService.logError(
        ErrorType.unknown,
        'NotificationManager initialized successfully',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.unknown,
        'Failed to initialize NotificationManager: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }
  
  /// Create Android notification channel with proper importance
  Future<void> _createNotificationChannel() async {
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      AppConstants.firebaseChannelId,
      AppConstants.firebaseChannelName,
      description: AppConstants.firebaseChannelDescription,
      importance: Importance.high,
      enableVibration: true,
      playSound: true,
    );
    
    await _notifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }
  
  /// Update app lifecycle state
  void updateAppLifecycleState(AppLifecycleState state) {
    final previousState = _currentState;
    _currentState = state;
    
    _errorService.logError(
      ErrorType.unknown,
      'App lifecycle state changed: $previousState -> $state',
      logToConsole: false,
    );
  }
  
  /// Determine if notification should be shown based on app state
  bool shouldShowNotification() {
    // Show notifications only when app is not in foreground
    return _currentState != AppLifecycleState.resumed;
  }
  
  /// Handle incoming Firebase message and decide whether to show notification
  Future<void> handleIncomingMessage(RemoteMessage message) async {
    try {
      if (!_isInitialized) {
        await initialize();
      }
      
      // Extract topic from message
      final topic = _extractTopicFromMessage(message);
      if (topic == null) {
        _errorService.logError(
          ErrorType.firebase,
          'Cannot extract topic from message: ${message.from}',
        );
        return;
      }
      
      // Only show notification if app is not in foreground
      if (shouldShowNotification()) {
        await showBackgroundNotification(message, topic);
      } else {
        _errorService.logError(
          ErrorType.unknown,
          'Notification suppressed - app is in foreground for topic: $topic',
          logToConsole: false,
        );
      }
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.firebase,
        'Failed to handle incoming message: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }
  
  /// Show rich notification with sender name and message preview
  Future<void> showBackgroundNotification(RemoteMessage message, String topic) async {
    try {
      // Extract notification content
      final title = _extractNotificationTitle(message, topic);
      final body = _extractNotificationBody(message);
      final senderName = _extractSenderName(message);
      
      // Create rich notification content
      final richBody = senderName != null ? '$senderName: $body' : body;
      
      // Create notification with deep linking payload
      const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        AppConstants.firebaseChannelId,
        AppConstants.firebaseChannelName,
        channelDescription: AppConstants.firebaseChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
        ticker: 'New message',
        enableVibration: true,
        playSound: true,
        // Enhanced styling for rich notifications
        styleInformation: BigTextStyleInformation(
          '',
          contentTitle: null,
          summaryText: null,
        ),
        // Action buttons for quick response (optional enhancement)
        actions: <AndroidNotificationAction>[
          AndroidNotificationAction(
            'open_conversation',
            'Open',
            showsUserInterface: true,
          ),
        ],
      );
      
      const NotificationDetails notificationDetails = NotificationDetails(
        android: androidDetails,
      );
      
      // Show notification with topic as payload for deep linking
      await _notifications.show(
        _generateNotificationId(topic),
        title,
        richBody,
        notificationDetails,
        payload: topic,
      );
      
      _errorService.logError(
        ErrorType.unknown,
        'Background notification shown for topic: $topic',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.firebase,
        'Failed to show background notification: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }
  
  /// Extract topic from Firebase message
  String? _extractTopicFromMessage(RemoteMessage message) {
    if (message.from != null && message.from!.startsWith("/topics/")) {
      return message.from!.replaceFirst("/topics/", "");
    }
    return null;
  }
  
  /// Extract notification title with fallback
  String _extractNotificationTitle(RemoteMessage message, String topic) {
    // Priority: notification.title > data.title > topic-based title
    if (message.notification?.title != null && message.notification!.title!.isNotEmpty) {
      return message.notification!.title!;
    }
    
    if (message.data['title'] != null && message.data['title'].toString().isNotEmpty) {
      return message.data['title'].toString();
    }
    
    // Generate topic-based title
    return 'New message in ${_formatTopicName(topic)}';
  }
  
  /// Extract notification body with fallback
  String _extractNotificationBody(RemoteMessage message) {
    // Priority: notification.body > data.body > data.message > default
    if (message.notification?.body != null && message.notification!.body!.isNotEmpty) {
      return message.notification!.body!;
    }
    
    if (message.data['body'] != null && message.data['body'].toString().isNotEmpty) {
      return message.data['body'].toString();
    }
    
    if (message.data['message'] != null && message.data['message'].toString().isNotEmpty) {
      return message.data['message'].toString();
    }
    
    return 'You have a new message';
  }
  
  /// Extract sender name from message data
  String? _extractSenderName(RemoteMessage message) {
    // Check various possible sender fields
    final senderFields = ['sender', 'senderName', 'from_name', 'author', 'username'];
    
    for (final field in senderFields) {
      final value = message.data[field];
      if (value != null && value.toString().isNotEmpty) {
        return value.toString();
      }
    }
    
    return null;
  }
  
  /// Format topic name for display
  String _formatTopicName(String topic) {
    // Convert topic name to readable format
    return topic
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .split(' ')
        .map((word) => word.isNotEmpty ? '${word[0].toUpperCase()}${word.substring(1)}' : '')
        .join(' ');
  }
  
  /// Generate unique notification ID based on topic
  int _generateNotificationId(String topic) {
    // Use topic hash to generate consistent ID for the same topic
    // This allows replacing previous notifications from the same topic
    return topic.hashCode.abs() % 2147483647; // Ensure positive 32-bit integer
  }
  
  /// Handle notification tap for deep linking
  void _handleNotificationTap(NotificationResponse response) {
    try {
      final payload = response.payload;
      if (payload != null && payload.isNotEmpty) {
        // Navigate to the specific conversation/topic
        _navigationController.add(payload);
        
        _errorService.logError(
          ErrorType.unknown,
          'Notification tapped - navigating to topic: $payload',
          logToConsole: false,
        );
      }
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.unknown,
        'Failed to handle notification tap: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }
  
  /// Cancel all notifications
  Future<void> cancelAllNotifications() async {
    try {
      await _notifications.cancelAll();
      
      _errorService.logError(
        ErrorType.unknown,
        'All notifications cancelled',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.unknown,
        'Failed to cancel notifications: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }
  
  /// Cancel notification for specific topic
  Future<void> cancelTopicNotification(String topic) async {
    try {
      final notificationId = _generateNotificationId(topic);
      await _notifications.cancel(notificationId);
      
      _errorService.logError(
        ErrorType.unknown,
        'Notification cancelled for topic: $topic',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.unknown,
        'Failed to cancel notification for topic $topic: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }
  
  /// Check if notifications are enabled
  Future<bool> areNotificationsEnabled() async {
    try {
      final androidImplementation = _notifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidImplementation != null) {
        return await androidImplementation.areNotificationsEnabled() ?? false;
      }
      return false;
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.unknown,
        'Failed to check notification permissions: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      return false;
    }
  }
  
  /// Request notification permissions
  Future<bool> requestPermissions() async {
    try {
      final androidImplementation = _notifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidImplementation != null) {
        return await androidImplementation.requestNotificationsPermission() ?? false;
      }
      return false;
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.unknown,
        'Failed to request notification permissions: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      return false;
    }
  }
  
  /// Dispose resources
  void dispose() {
    _navigationController.close();
  }
}