import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:sqflite/sqflite.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../constants/app_constants.dart';

enum ErrorType {
  network,
  firebase,
  database,
  permission,
  storage,
  validation,
  loading,
  notification,
  persistence,
  unreadCount,
  unknown,
}

enum ErrorSeverity {
  low,      // Non-critical errors that don't affect core functionality
  medium,   // Errors that affect some features but app remains usable
  high,     // Critical errors that significantly impact user experience
  critical, // Fatal errors that prevent app from functioning
}

enum RecoveryAction {
  retry,
  refresh,
  restart,
  reconfigure,
  ignore,
  manual,
}

class AppError {
  final ErrorType type;
  final String message;
  final dynamic originalError;
  final StackTrace? stackTrace;
  final DateTime timestamp;
  final ErrorSeverity severity;
  final String? component;
  final Map<String, dynamic>? context;
  final List<RecoveryAction> suggestedActions;
  final String? recoveryInstructions;

  AppError({
    required this.type,
    required this.message,
    this.originalError,
    this.stackTrace,
    DateTime? timestamp,
    this.severity = ErrorSeverity.medium,
    this.component,
    this.context,
    this.suggestedActions = const [],
    this.recoveryInstructions,
  }) : timestamp = timestamp ?? DateTime.now();

  @override
  String toString() {
    return 'AppError(type: $type, severity: $severity, component: $component, message: $message, timestamp: $timestamp)';
  }

  String get userFriendlyMessage {
    switch (type) {
      case ErrorType.network:
        return 'Network connection failed. Please check your internet connection and try again.';
      case ErrorType.firebase:
        return 'Connection to messaging service failed. Some features may not work properly.';
      case ErrorType.database:
        return 'Data storage error occurred. Your messages may not be saved properly.';
      case ErrorType.permission:
        return 'Permission required. Please grant the necessary permissions to continue.';
      case ErrorType.storage:
        return 'Storage error occurred. Some settings may not be saved.';
      case ErrorType.validation:
        return 'Invalid input: $message';
      case ErrorType.loading:
        return 'App initialization failed. Please restart the app.';
      case ErrorType.notification:
        return 'Notification system error. You may not receive message alerts.';
      case ErrorType.persistence:
        return 'Message saving failed. Some messages may be lost.';
      case ErrorType.unreadCount:
        return 'Unread count calculation failed. Badge counts may be incorrect.';
      case ErrorType.unknown:
      default:
        return 'An unexpected error occurred. Please try again.';
    }
  }

  String get technicalDetails {
    final buffer = StringBuffer();
    buffer.writeln('Error Type: ${type.name}');
    buffer.writeln('Severity: ${severity.name}');
    if (component != null) buffer.writeln('Component: $component');
    buffer.writeln('Message: $message');
    buffer.writeln('Timestamp: $timestamp');
    if (originalError != null) buffer.writeln('Original Error: $originalError');
    if (context != null && context!.isNotEmpty) {
      buffer.writeln('Context: ${context.toString()}');
    }
    return buffer.toString();
  }

  Map<String, dynamic> toJson() {
    return {
      'type': type.name,
      'severity': severity.name,
      'component': component,
      'message': message,
      'timestamp': timestamp.toIso8601String(),
      'originalError': originalError?.toString(),
      'context': context,
      'suggestedActions': suggestedActions.map((a) => a.name).toList(),
      'recoveryInstructions': recoveryInstructions,
    };
  }
}

class ErrorService {
  static final ErrorService _instance = ErrorService._internal();
  factory ErrorService() => _instance;
  ErrorService._internal();

  final List<AppError> _errorLog = [];
  final StreamController<AppError> _errorStreamController = StreamController<AppError>.broadcast();
  final Map<String, int> _errorCounts = {};
  final Map<String, DateTime> _lastErrorTimes = {};
  
  static const int _maxLogSize = 500;
  static const int _maxSimilarErrors = 10;
  static const Duration _errorThrottleDuration = Duration(minutes: 1);

  /// Stream of errors for real-time monitoring
  Stream<AppError> get errorStream => _errorStreamController.stream;

  /// Enhanced error logging with context and recovery suggestions
  void logError(
    ErrorType type,
    String message, {
    dynamic originalError,
    StackTrace? stackTrace,
    bool logToConsole = true,
    ErrorSeverity severity = ErrorSeverity.medium,
    String? component,
    Map<String, dynamic>? context,
    List<RecoveryAction> suggestedActions = const [],
    String? recoveryInstructions,
  }) {
    // Check for error throttling to prevent spam
    final errorKey = '${type.name}_${component ?? 'unknown'}_$message';
    if (_shouldThrottleError(errorKey)) {
      return;
    }

    final error = AppError(
      type: type,
      message: message,
      originalError: originalError,
      stackTrace: stackTrace,
      severity: severity,
      component: component,
      context: context,
      suggestedActions: suggestedActions.isNotEmpty ? suggestedActions : _getDefaultRecoveryActions(type),
      recoveryInstructions: recoveryInstructions ?? _getDefaultRecoveryInstructions(type),
    );

    _addErrorToLog(error);
    _updateErrorCounts(errorKey);
    _errorStreamController.add(error);

    if (logToConsole) {
      _printError(error);
    }

    // Handle critical errors immediately
    if (severity == ErrorSeverity.critical) {
      _handleCriticalError(error);
    }
  }

  /// Enhanced Firebase error logging with recovery suggestions
  void logFirebaseError(FirebaseException error, {String? context, String? component}) {
    final message = context != null ? '$context: ${error.message}' : error.message ?? 'Unknown Firebase error';
    
    ErrorSeverity severity = ErrorSeverity.medium;
    List<RecoveryAction> actions = [RecoveryAction.retry, RecoveryAction.refresh];
    
    // Determine severity based on error code
    if (error.code == 'network-request-failed') {
      severity = ErrorSeverity.high;
      actions = [RecoveryAction.retry, RecoveryAction.refresh];
    } else if (error.code == 'invalid-api-key' || error.code == 'app-not-authorized') {
      severity = ErrorSeverity.critical;
      actions = [RecoveryAction.reconfigure];
    }
    
    logError(
      ErrorType.firebase,
      message,
      originalError: error,
      stackTrace: StackTrace.current,
      severity: severity,
      component: component ?? 'FirebaseService',
      context: {'errorCode': error.code, 'plugin': error.plugin},
      suggestedActions: actions,
    );
  }

  /// Enhanced database error logging with recovery suggestions
  void logDatabaseError(DatabaseException error, {String? context, String? component}) {
    final message = context != null ? '$context: ${error.toString()}' : error.toString();
    
    ErrorSeverity severity = ErrorSeverity.high;
    List<RecoveryAction> actions = [RecoveryAction.retry];
    
    // Determine severity and actions based on error type
    if (error.toString().contains('database is locked')) {
      actions = [RecoveryAction.retry, RecoveryAction.restart];
    } else if (error.toString().contains('no such table')) {
      severity = ErrorSeverity.critical;
      actions = [RecoveryAction.restart, RecoveryAction.reconfigure];
    }
    
    logError(
      ErrorType.database,
      message,
      originalError: error,
      stackTrace: StackTrace.current,
      severity: severity,
      component: component ?? 'DatabaseService',
      suggestedActions: actions,
    );
  }

  /// Enhanced network error logging with recovery suggestions
  void logNetworkError(dynamic error, {String? context, String? component}) {
    final message = context != null ? '$context: $error' : error.toString();
    
    ErrorSeverity severity = ErrorSeverity.medium;
    List<RecoveryAction> actions = [RecoveryAction.retry, RecoveryAction.refresh];
    
    // Determine severity based on error type
    if (error is SocketException) {
      severity = ErrorSeverity.high;
      actions = [RecoveryAction.retry, RecoveryAction.refresh];
    } else if (error is TimeoutException) {
      severity = ErrorSeverity.medium;
      actions = [RecoveryAction.retry];
    }
    
    logError(
      ErrorType.network,
      message,
      originalError: error,
      stackTrace: StackTrace.current,
      severity: severity,
      component: component ?? 'NetworkService',
      context: {'errorType': error.runtimeType.toString()},
      suggestedActions: actions,
    );
  }

  /// Enhanced validation error logging
  void logValidationError(String validationMessage, {String? component, Map<String, dynamic>? context}) {
    logError(
      ErrorType.validation,
      validationMessage,
      stackTrace: StackTrace.current,
      severity: ErrorSeverity.low,
      component: component ?? 'ValidationService',
      context: context,
      suggestedActions: [RecoveryAction.manual],
    );
  }

  /// Log loading state errors
  void logLoadingError(String message, {String? component, Map<String, dynamic>? context}) {
    logError(
      ErrorType.loading,
      message,
      stackTrace: StackTrace.current,
      severity: ErrorSeverity.high,
      component: component ?? 'LoadingStateManager',
      context: context,
      suggestedActions: [RecoveryAction.retry, RecoveryAction.restart],
    );
  }

  /// Log notification system errors
  void logNotificationError(String message, {dynamic originalError, String? component, Map<String, dynamic>? context}) {
    logError(
      ErrorType.notification,
      message,
      originalError: originalError,
      stackTrace: StackTrace.current,
      severity: ErrorSeverity.medium,
      component: component ?? 'NotificationManager',
      context: context,
      suggestedActions: [RecoveryAction.retry, RecoveryAction.refresh],
    );
  }

  /// Log message persistence errors
  void logPersistenceError(String message, {dynamic originalError, String? component, Map<String, dynamic>? context}) {
    logError(
      ErrorType.persistence,
      message,
      originalError: originalError,
      stackTrace: StackTrace.current,
      severity: ErrorSeverity.high,
      component: component ?? 'MessagePersistenceManager',
      context: context,
      suggestedActions: [RecoveryAction.retry, RecoveryAction.refresh],
    );
  }

  /// Log unread count calculation errors
  void logUnreadCountError(String message, {dynamic originalError, String? component, Map<String, dynamic>? context}) {
    logError(
      ErrorType.unreadCount,
      message,
      originalError: originalError,
      stackTrace: StackTrace.current,
      severity: ErrorSeverity.low,
      component: component ?? 'UnreadCountManager',
      context: context,
      suggestedActions: [RecoveryAction.refresh, RecoveryAction.retry],
    );
  }

  /// Get recent errors (last 20)
  List<AppError> get recentErrors => List.unmodifiable(_errorLog.reversed.take(20));

  /// Get errors by type
  List<AppError> getErrorsByType(ErrorType type) {
    return _errorLog.where((error) => error.type == type).toList();
  }

  /// Get errors by severity
  List<AppError> getErrorsBySeverity(ErrorSeverity severity) {
    return _errorLog.where((error) => error.severity == severity).toList();
  }

  /// Get errors by component
  List<AppError> getErrorsByComponent(String component) {
    return _errorLog.where((error) => error.component == component).toList();
  }

  /// Get critical errors that need immediate attention
  List<AppError> get criticalErrors => getErrorsBySeverity(ErrorSeverity.critical);

  /// Get error statistics
  Map<String, dynamic> getErrorStatistics() {
    final stats = <String, dynamic>{};
    
    // Count by type
    final typeStats = <String, int>{};
    for (final error in _errorLog) {
      typeStats[error.type.name] = (typeStats[error.type.name] ?? 0) + 1;
    }
    stats['byType'] = typeStats;
    
    // Count by severity
    final severityStats = <String, int>{};
    for (final error in _errorLog) {
      severityStats[error.severity.name] = (severityStats[error.severity.name] ?? 0) + 1;
    }
    stats['bySeverity'] = severityStats;
    
    // Count by component
    final componentStats = <String, int>{};
    for (final error in _errorLog) {
      final component = error.component ?? 'unknown';
      componentStats[component] = (componentStats[component] ?? 0) + 1;
    }
    stats['byComponent'] = componentStats;
    
    stats['totalErrors'] = _errorLog.length;
    stats['recentErrors'] = _errorLog.where((e) => 
      DateTime.now().difference(e.timestamp).inHours < 24).length;
    
    return stats;
  }

  /// Clear all errors
  void clearErrors() {
    _errorLog.clear();
    _errorCounts.clear();
    _lastErrorTimes.clear();
  }

  /// Clear errors older than specified duration
  void clearOldErrors({Duration maxAge = const Duration(days: 7)}) {
    final cutoff = DateTime.now().subtract(maxAge);
    _errorLog.removeWhere((error) => error.timestamp.isBefore(cutoff));
  }

  /// Check if error should be throttled to prevent spam
  bool _shouldThrottleError(String errorKey) {
    final count = _errorCounts[errorKey] ?? 0;
    final lastTime = _lastErrorTimes[errorKey];
    
    if (count >= _maxSimilarErrors) {
      if (lastTime != null && 
          DateTime.now().difference(lastTime) < _errorThrottleDuration) {
        return true;
      } else {
        // Reset count after throttle duration
        _errorCounts[errorKey] = 0;
      }
    }
    
    return false;
  }

  /// Add error to log with size management
  void _addErrorToLog(AppError error) {
    _errorLog.add(error);
    if (_errorLog.length > _maxLogSize) {
      _errorLog.removeAt(0);
    }
  }

  /// Update error counts for throttling
  void _updateErrorCounts(String errorKey) {
    _errorCounts[errorKey] = (_errorCounts[errorKey] ?? 0) + 1;
    _lastErrorTimes[errorKey] = DateTime.now();
  }

  /// Get default recovery actions for error type
  List<RecoveryAction> _getDefaultRecoveryActions(ErrorType type) {
    switch (type) {
      case ErrorType.network:
        return [RecoveryAction.retry, RecoveryAction.refresh];
      case ErrorType.firebase:
        return [RecoveryAction.retry, RecoveryAction.refresh];
      case ErrorType.database:
        return [RecoveryAction.retry, RecoveryAction.restart];
      case ErrorType.permission:
        return [RecoveryAction.manual, RecoveryAction.reconfigure];
      case ErrorType.storage:
        return [RecoveryAction.retry, RecoveryAction.restart];
      case ErrorType.validation:
        return [RecoveryAction.manual];
      case ErrorType.loading:
        return [RecoveryAction.retry, RecoveryAction.restart];
      case ErrorType.notification:
        return [RecoveryAction.retry, RecoveryAction.refresh];
      case ErrorType.persistence:
        return [RecoveryAction.retry, RecoveryAction.refresh];
      case ErrorType.unreadCount:
        return [RecoveryAction.refresh, RecoveryAction.retry];
      case ErrorType.unknown:
        return [RecoveryAction.retry, RecoveryAction.restart];
    }
  }

  /// Get default recovery instructions for error type
  String _getDefaultRecoveryInstructions(ErrorType type) {
    switch (type) {
      case ErrorType.network:
        return 'Check your internet connection and try again. If the problem persists, try switching networks.';
      case ErrorType.firebase:
        return 'Try refreshing the app. If the problem continues, check your Firebase configuration.';
      case ErrorType.database:
        return 'Restart the app to resolve database issues. If problems persist, clear app data.';
      case ErrorType.permission:
        return 'Grant the required permissions in your device settings and restart the app.';
      case ErrorType.storage:
        return 'Free up storage space on your device and restart the app.';
      case ErrorType.validation:
        return 'Check your input and try again with valid data.';
      case ErrorType.loading:
        return 'Restart the app. If the problem persists, reinstall the application.';
      case ErrorType.notification:
        return 'Check notification permissions and try again. Restart the app if needed.';
      case ErrorType.persistence:
        return 'Try again. If messages continue to fail saving, restart the app.';
      case ErrorType.unreadCount:
        return 'Refresh the conversation list. The counts should update automatically.';
      case ErrorType.unknown:
        return 'Try restarting the app. If the problem persists, contact support.';
    }
  }

  /// Handle critical errors that need immediate attention
  void _handleCriticalError(AppError error) {
    // Log critical error with maximum detail
    if (kDebugMode) {
      print('🚨 CRITICAL ERROR: ${error.technicalDetails}');
    }
    
    // Could add additional critical error handling here:
    // - Send crash reports
    // - Trigger emergency recovery procedures
    // - Notify monitoring systems
  }

  /// Enhanced error printing with better formatting
  void _printError(AppError error) {
    if (kDebugMode) {
      final severityIcon = _getSeverityIcon(error.severity);
      print('$severityIcon ${error.type.name.toUpperCase()}: ${error.message}');
      
      if (error.component != null) {
        print('   Component: ${error.component}');
      }
      
      if (error.originalError != null) {
        print('   Original: ${error.originalError}');
      }
      
      if (error.context != null && error.context!.isNotEmpty) {
        print('   Context: ${error.context}');
      }
      
      if (error.suggestedActions.isNotEmpty) {
        print('   Suggested Actions: ${error.suggestedActions.map((a) => a.name).join(', ')}');
      }
      
      if (error.stackTrace != null && error.severity == ErrorSeverity.critical) {
        print('   Stack: ${error.stackTrace}');
      }
    }
  }

  /// Get icon for error severity
  String _getSeverityIcon(ErrorSeverity severity) {
    switch (severity) {
      case ErrorSeverity.low:
        return '⚠️';
      case ErrorSeverity.medium:
        return '❌';
      case ErrorSeverity.high:
        return '🔥';
      case ErrorSeverity.critical:
        return '🚨';
    }
  }

  /// Dispose resources
  void dispose() {
    _errorStreamController.close();
  }
}
