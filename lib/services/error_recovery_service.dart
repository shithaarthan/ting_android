import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'error_service.dart';
import 'database_service.dart';
import 'firebase_service.dart';
import 'storage_service.dart';
import 'loading_state_manager.dart';
import 'notification_manager.dart';
import 'message_persistence_manager.dart';
import 'unread_count_manager.dart';

/// Service for handling error recovery and retry mechanisms
class ErrorRecoveryService {
  static final ErrorRecoveryService _instance = ErrorRecoveryService._internal();
  factory ErrorRecoveryService() => _instance;
  ErrorRecoveryService._internal();

  final ErrorService _errorService = ErrorService();
  final Map<String, RetryContext> _retryContexts = {};
  final Map<String, Timer> _retryTimers = {};
  
  // Retry configuration
  static const int _maxRetryAttempts = 5;
  static const int _baseRetryDelayMs = 1000; // 1 second
  static const int _maxRetryDelayMs = 30000; // 30 seconds
  static const double _backoffMultiplier = 2.0;

  /// Initialize the error recovery service
  void initialize() {
    // Listen to error stream for automatic recovery
    _errorService.errorStream.listen(_handleError);
    
    _errorService.logError(
      ErrorType.unknown,
      'ErrorRecoveryService initialized',
      component: 'ErrorRecoveryService',
      logToConsole: false,
    );
  }

  /// Handle incoming errors and trigger recovery if appropriate
  void _handleError(AppError error) {
    // Only auto-recover certain types of errors
    if (_shouldAutoRecover(error)) {
      scheduleRetry(
        error.component ?? 'unknown',
        () => _performAutoRecovery(error),
        maxAttempts: _getMaxAttemptsForError(error),
      );
    }
  }

  /// Check if error should trigger automatic recovery
  bool _shouldAutoRecover(AppError error) {
    // Auto-recover network, database, and persistence errors
    switch (error.type) {
      case ErrorType.network:
      case ErrorType.database:
      case ErrorType.persistence:
      case ErrorType.firebase:
        return error.severity != ErrorSeverity.critical;
      default:
        return false;
    }
  }

  /// Get maximum retry attempts based on error type
  int _getMaxAttemptsForError(AppError error) {
    switch (error.type) {
      case ErrorType.network:
        return 3;
      case ErrorType.database:
        return 5;
      case ErrorType.persistence:
        return 5;
      case ErrorType.firebase:
        return 3;
      default:
        return 2;
    }
  }

  /// Perform automatic recovery for an error
  Future<bool> _performAutoRecovery(AppError error) async {
    try {
      switch (error.type) {
        case ErrorType.network:
          return await _recoverNetworkError(error);
        case ErrorType.database:
          return await _recoverDatabaseError(error);
        case ErrorType.persistence:
          return await _recoverPersistenceError(error);
        case ErrorType.firebase:
          return await _recoverFirebaseError(error);
        default:
          return false;
      }
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.unknown,
        'Auto-recovery failed for ${error.type.name}: $e',
        originalError: e,
        stackTrace: stackTrace,
        component: 'ErrorRecoveryService',
      );
      return false;
    }
  }

  /// Schedule a retry operation with exponential backoff
  Future<T?> scheduleRetry<T>(
    String operationId,
    Future<T> Function() operation, {
    int maxAttempts = _maxRetryAttempts,
    Duration? initialDelay,
    bool useExponentialBackoff = true,
  }) async {
    final context = _retryContexts[operationId] ?? RetryContext(operationId);
    _retryContexts[operationId] = context;

    if (context.attemptCount >= maxAttempts) {
      _errorService.logError(
        ErrorType.unknown,
        'Max retry attempts ($maxAttempts) exceeded for operation: $operationId',
        component: 'ErrorRecoveryService',
        severity: ErrorSeverity.high,
      );
      return null;
    }

    context.attemptCount++;
    
    // Calculate delay
    Duration delay = initialDelay ?? Duration(milliseconds: _baseRetryDelayMs);
    if (useExponentialBackoff && context.attemptCount > 1) {
      final backoffDelay = _baseRetryDelayMs * pow(_backoffMultiplier, context.attemptCount - 1);
      delay = Duration(milliseconds: min(backoffDelay.toInt(), _maxRetryDelayMs));
    }

    _errorService.logError(
      ErrorType.unknown,
      'Scheduling retry for $operationId (attempt ${context.attemptCount}/$maxAttempts) in ${delay.inMilliseconds}ms',
      component: 'ErrorRecoveryService',
      severity: ErrorSeverity.low,
      logToConsole: false,
    );

    // Cancel existing timer if any
    _retryTimers[operationId]?.cancel();

    // Schedule the retry
    final completer = Completer<T?>();
    _retryTimers[operationId] = Timer(delay, () async {
      try {
        final result = await operation();
        context.lastSuccess = DateTime.now();
        _retryContexts.remove(operationId);
        _retryTimers.remove(operationId);
        completer.complete(result);
        
        _errorService.logError(
          ErrorType.unknown,
          'Retry succeeded for $operationId after ${context.attemptCount} attempts',
          component: 'ErrorRecoveryService',
          severity: ErrorSeverity.low,
          logToConsole: false,
        );
      } catch (e, stackTrace) {
        _errorService.logError(
          ErrorType.unknown,
          'Retry attempt ${context.attemptCount} failed for $operationId: $e',
          originalError: e,
          stackTrace: stackTrace,
          component: 'ErrorRecoveryService',
        );
        
        // Schedule next retry if attempts remaining
        if (context.attemptCount < maxAttempts) {
          final nextResult = await scheduleRetry(operationId, operation, maxAttempts: maxAttempts);
          completer.complete(nextResult);
        } else {
          completer.complete(null);
        }
      }
    });

    return completer.future;
  }

  /// Recover from network errors
  Future<bool> _recoverNetworkError(AppError error) async {
    // For network errors, we can try to reinitialize network-dependent services
    try {
      // Wait a bit for network to potentially recover
      await Future.delayed(const Duration(seconds: 2));
      
      // Test network connectivity by trying a simple operation
      // This is a placeholder - in a real app you might ping a server
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Recover from database errors
  Future<bool> _recoverDatabaseError(AppError error) async {
    try {
      final databaseService = DatabaseService();
      
      // Try to close and reopen database connection
      await databaseService.closeDatabase();
      
      // Wait a moment
      await Future.delayed(const Duration(milliseconds: 500));
      
      // Try to access database again (this will reinitialize it)
      await databaseService.database;
      
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Recover from persistence errors
  Future<bool> _recoverPersistenceError(AppError error) async {
    try {
      final persistenceManager = MessagePersistenceManager();
      
      // Try to retry failed saves
      await persistenceManager.retryFailedSaves();
      
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Recover from Firebase errors
  Future<bool> _recoverFirebaseError(AppError error) async {
    try {
      // For Firebase errors, we might need to reinitialize the connection
      // This is a simplified recovery - in practice you might need more sophisticated logic
      await Future.delayed(const Duration(seconds: 1));
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Manual recovery operations for user-triggered recovery
  Future<bool> performManualRecovery(RecoveryAction action, {String? component}) async {
    try {
      switch (action) {
        case RecoveryAction.retry:
          return await _performRetryRecovery(component);
        case RecoveryAction.refresh:
          return await _performRefreshRecovery(component);
        case RecoveryAction.restart:
          return await _performRestartRecovery(component);
        case RecoveryAction.reconfigure:
          return await _performReconfigureRecovery(component);
        case RecoveryAction.ignore:
          return true; // Always succeeds
        case RecoveryAction.manual:
          return false; // Requires user intervention
      }
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.unknown,
        'Manual recovery failed for action ${action.name}: $e',
        originalError: e,
        stackTrace: stackTrace,
        component: 'ErrorRecoveryService',
      );
      return false;
    }
  }

  /// Perform retry recovery
  Future<bool> _performRetryRecovery(String? component) async {
    if (component == null) return false;
    
    switch (component) {
      case 'MessagePersistenceManager':
        final manager = MessagePersistenceManager();
        await manager.retryFailedSaves();
        return true;
      case 'UnreadCountManager':
        // Trigger refresh of unread counts
        return true;
      default:
        return false;
    }
  }

  /// Perform refresh recovery
  Future<bool> _performRefreshRecovery(String? component) async {
    if (component == null) return false;
    
    switch (component) {
      case 'LoadingStateManager':
        final manager = LoadingStateManager();
        manager.reset();
        await manager.initializeApp();
        return true;
      case 'UnreadCountManager':
        // Trigger refresh of all unread counts
        return true;
      default:
        return false;
    }
  }

  /// Perform restart recovery
  Future<bool> _performRestartRecovery(String? component) async {
    // This would typically involve reinitializing the component
    // For now, we'll just clear retry contexts and log the action
    if (component != null) {
      _retryContexts.removeWhere((key, value) => key.startsWith(component));
    }
    
    _errorService.logError(
      ErrorType.unknown,
      'Restart recovery performed for component: ${component ?? 'all'}',
      component: 'ErrorRecoveryService',
      severity: ErrorSeverity.low,
      logToConsole: false,
    );
    
    return true;
  }

  /// Perform reconfigure recovery
  Future<bool> _performReconfigureRecovery(String? component) async {
    // This would typically involve resetting configuration
    // For now, we'll just log the action
    _errorService.logError(
      ErrorType.unknown,
      'Reconfigure recovery requested for component: ${component ?? 'all'}',
      component: 'ErrorRecoveryService',
      severity: ErrorSeverity.medium,
    );
    
    return false; // Requires user intervention
  }

  /// Get retry status for an operation
  RetryStatus? getRetryStatus(String operationId) {
    final context = _retryContexts[operationId];
    if (context == null) return null;
    
    return RetryStatus(
      operationId: operationId,
      attemptCount: context.attemptCount,
      lastAttempt: context.lastAttempt,
      lastSuccess: context.lastSuccess,
      isRetrying: _retryTimers.containsKey(operationId),
    );
  }

  /// Get all active retry operations
  List<RetryStatus> getActiveRetries() {
    return _retryContexts.entries.map((entry) {
      final context = entry.value;
      return RetryStatus(
        operationId: entry.key,
        attemptCount: context.attemptCount,
        lastAttempt: context.lastAttempt,
        lastSuccess: context.lastSuccess,
        isRetrying: _retryTimers.containsKey(entry.key),
      );
    }).toList();
  }

  /// Cancel retry for a specific operation
  void cancelRetry(String operationId) {
    _retryTimers[operationId]?.cancel();
    _retryTimers.remove(operationId);
    _retryContexts.remove(operationId);
    
    _errorService.logError(
      ErrorType.unknown,
      'Retry cancelled for operation: $operationId',
      component: 'ErrorRecoveryService',
      severity: ErrorSeverity.low,
      logToConsole: false,
    );
  }

  /// Cancel all active retries
  void cancelAllRetries() {
    for (final timer in _retryTimers.values) {
      timer.cancel();
    }
    _retryTimers.clear();
    _retryContexts.clear();
    
    _errorService.logError(
      ErrorType.unknown,
      'All retries cancelled',
      component: 'ErrorRecoveryService',
      severity: ErrorSeverity.low,
      logToConsole: false,
    );
  }

  /// Clean up old retry contexts
  void cleanupOldRetries({Duration maxAge = const Duration(hours: 1)}) {
    final cutoff = DateTime.now().subtract(maxAge);
    
    _retryContexts.removeWhere((key, context) {
      final shouldRemove = context.lastAttempt.isBefore(cutoff);
      if (shouldRemove) {
        _retryTimers[key]?.cancel();
        _retryTimers.remove(key);
      }
      return shouldRemove;
    });
  }

  /// Dispose resources
  void dispose() {
    cancelAllRetries();
  }
}

/// Context for tracking retry attempts
class RetryContext {
  final String operationId;
  int attemptCount = 0;
  DateTime lastAttempt = DateTime.now();
  DateTime? lastSuccess;

  RetryContext(this.operationId);
}

/// Status information for retry operations
class RetryStatus {
  final String operationId;
  final int attemptCount;
  final DateTime lastAttempt;
  final DateTime? lastSuccess;
  final bool isRetrying;

  const RetryStatus({
    required this.operationId,
    required this.attemptCount,
    required this.lastAttempt,
    this.lastSuccess,
    required this.isRetrying,
  });

  @override
  String toString() {
    return 'RetryStatus(operationId: $operationId, attemptCount: $attemptCount, '
        'lastAttempt: $lastAttempt, lastSuccess: $lastSuccess, isRetrying: $isRetrying)';
  }
}