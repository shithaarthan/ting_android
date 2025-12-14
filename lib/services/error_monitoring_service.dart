import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'error_service.dart';
import 'storage_service.dart';

/// Service for monitoring, tracking, and analyzing application errors
class ErrorMonitoringService {
  static final ErrorMonitoringService _instance = ErrorMonitoringService._internal();
  factory ErrorMonitoringService() => _instance;
  ErrorMonitoringService._internal();

  final ErrorService _errorService = ErrorService();
  final StorageService _storageService = StorageService();
  
  final StreamController<ErrorMetrics> _metricsController = StreamController<ErrorMetrics>.broadcast();
  
  Timer? _metricsTimer;
  ErrorMetrics _currentMetrics = ErrorMetrics.empty();
  
  static const Duration _metricsUpdateInterval = Duration(minutes: 5);
  static const String _storageKeyErrorMetrics = 'error_metrics_history';
  static const int _maxMetricsHistory = 100;

  /// Stream of error metrics updates
  Stream<ErrorMetrics> get metricsStream => _metricsController.stream;

  /// Current error metrics
  ErrorMetrics get currentMetrics => _currentMetrics;

  /// Initialize the error monitoring service
  Future<void> initialize() async {
    // Listen to error stream for real-time monitoring
    _errorService.errorStream.listen(_handleError);
    
    // Load historical metrics
    await _loadMetricsHistory();
    
    // Start periodic metrics calculation
    _startMetricsTimer();
    
    _errorService.logError(
      ErrorType.unknown,
      'ErrorMonitoringService initialized',
      component: 'ErrorMonitoringService',
      logToConsole: false,
    );
  }

  /// Handle incoming errors for real-time monitoring
  void _handleError(AppError error) {
    _updateCurrentMetrics(error);
    _checkErrorThresholds(error);
  }

  /// Update current metrics with new error
  void _updateCurrentMetrics(AppError error) {
    _currentMetrics = _currentMetrics.addError(error);
    _metricsController.add(_currentMetrics);
  }

  /// Check if error thresholds are exceeded
  void _checkErrorThresholds(AppError error) {
    final now = DateTime.now();
    final oneHour = now.subtract(const Duration(hours: 1));
    
    // Count recent errors of same type
    final recentSameTypeErrors = _errorService.recentErrors
        .where((e) => e.type == error.type && e.timestamp.isAfter(oneHour))
        .length;
    
    // Alert if too many errors of same type in short time
    if (recentSameTypeErrors >= 10) {
      _errorService.logError(
        ErrorType.unknown,
        'High error rate detected for ${error.type.name}: $recentSameTypeErrors errors in last hour',
        component: 'ErrorMonitoringService',
        severity: ErrorSeverity.high,
        context: {
          'errorType': error.type.name,
          'count': recentSameTypeErrors,
          'timeWindow': '1 hour',
        },
      );
    }
    
    // Alert if critical error
    if (error.severity == ErrorSeverity.critical) {
      _errorService.logError(
        ErrorType.unknown,
        'Critical error detected: ${error.message}',
        component: 'ErrorMonitoringService',
        severity: ErrorSeverity.critical,
        context: {
          'originalError': error.toJson(),
        },
      );
    }
  }

  /// Start periodic metrics calculation timer
  void _startMetricsTimer() {
    _metricsTimer?.cancel();
    _metricsTimer = Timer.periodic(_metricsUpdateInterval, (_) {
      _calculateAndSaveMetrics();
    });
  }

  /// Calculate comprehensive error metrics
  Future<void> _calculateAndSaveMetrics() async {
    try {
      final now = DateTime.now();
      final errors = _errorService.recentErrors;
      
      // Calculate time-based metrics
      final last24Hours = now.subtract(const Duration(hours: 24));
      final lastHour = now.subtract(const Duration(hours: 1));
      final last15Minutes = now.subtract(const Duration(minutes: 15));
      
      final errors24h = errors.where((e) => e.timestamp.isAfter(last24Hours)).toList();
      final errors1h = errors.where((e) => e.timestamp.isAfter(lastHour)).toList();
      final errors15m = errors.where((e) => e.timestamp.isAfter(last15Minutes)).toList();
      
      // Calculate error rates
      final errorRate24h = errors24h.length / 24.0; // errors per hour
      final errorRate1h = errors1h.length / 1.0; // errors per hour
      final errorRate15m = errors15m.length / 0.25; // errors per hour
      
      // Calculate severity distribution
      final severityDistribution = <ErrorSeverity, int>{};
      for (final error in errors24h) {
        severityDistribution[error.severity] = (severityDistribution[error.severity] ?? 0) + 1;
      }
      
      // Calculate type distribution
      final typeDistribution = <ErrorType, int>{};
      for (final error in errors24h) {
        typeDistribution[error.type] = (typeDistribution[error.type] ?? 0) + 1;
      }
      
      // Calculate component distribution
      final componentDistribution = <String, int>{};
      for (final error in errors24h) {
        final component = error.component ?? 'unknown';
        componentDistribution[component] = (componentDistribution[component] ?? 0) + 1;
      }
      
      // Find most frequent errors
      final errorPatterns = <String, int>{};
      for (final error in errors24h) {
        final pattern = '${error.type.name}_${error.component ?? 'unknown'}';
        errorPatterns[pattern] = (errorPatterns[pattern] ?? 0) + 1;
      }
      
      final topErrorPatterns = errorPatterns.entries
          .toList()
          ..sort((a, b) => b.value.compareTo(a.value));
      
      // Calculate health score (0-100)
      double healthScore = 100.0;
      
      // Reduce score based on error rates
      if (errorRate1h > 10) healthScore -= 30;
      else if (errorRate1h > 5) healthScore -= 20;
      else if (errorRate1h > 2) healthScore -= 10;
      
      // Reduce score based on critical errors
      final criticalErrors = errors24h.where((e) => e.severity == ErrorSeverity.critical).length;
      healthScore -= criticalErrors * 15;
      
      // Reduce score based on high severity errors
      final highErrors = errors24h.where((e) => e.severity == ErrorSeverity.high).length;
      healthScore -= highErrors * 5;
      
      healthScore = healthScore.clamp(0.0, 100.0);
      
      // Create metrics object
      final metrics = ErrorMetrics(
        timestamp: now,
        totalErrors: errors.length,
        errors24h: errors24h.length,
        errors1h: errors1h.length,
        errors15m: errors15m.length,
        errorRate24h: errorRate24h,
        errorRate1h: errorRate1h,
        errorRate15m: errorRate15m,
        severityDistribution: severityDistribution,
        typeDistribution: typeDistribution,
        componentDistribution: componentDistribution,
        topErrorPatterns: Map.fromEntries(topErrorPatterns.take(5)),
        healthScore: healthScore,
        criticalErrorCount: criticalErrors,
        highErrorCount: highErrors,
      );
      
      _currentMetrics = metrics;
      _metricsController.add(metrics);
      
      // Save to storage
      await _saveMetricsToStorage(metrics);
      
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.unknown,
        'Failed to calculate error metrics: $e',
        originalError: e,
        stackTrace: stackTrace,
        component: 'ErrorMonitoringService',
      );
    }
  }

  /// Save metrics to persistent storage
  Future<void> _saveMetricsToStorage(ErrorMetrics metrics) async {
    try {
      // Load existing history
      final historyJson = await _storageService.getString(_storageKeyErrorMetrics);
      List<Map<String, dynamic>> history = [];
      
      if (historyJson != null) {
        final decoded = jsonDecode(historyJson);
        if (decoded is List) {
          history = decoded.cast<Map<String, dynamic>>();
        }
      }
      
      // Add new metrics
      history.add(metrics.toJson());
      
      // Keep only recent history
      if (history.length > _maxMetricsHistory) {
        history = history.sublist(history.length - _maxMetricsHistory);
      }
      
      // Save back to storage
      await _storageService.setString(_storageKeyErrorMetrics, jsonEncode(history));
      
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to save error metrics to storage: $e',
        originalError: e,
        stackTrace: stackTrace,
        component: 'ErrorMonitoringService',
      );
    }
  }

  /// Load metrics history from storage
  Future<void> _loadMetricsHistory() async {
    try {
      final historyJson = await _storageService.getString(_storageKeyErrorMetrics);
      if (historyJson != null) {
        final decoded = jsonDecode(historyJson);
        if (decoded is List && decoded.isNotEmpty) {
          final lastMetrics = decoded.last as Map<String, dynamic>;
          _currentMetrics = ErrorMetrics.fromJson(lastMetrics);
        }
      }
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to load error metrics history: $e',
        originalError: e,
        stackTrace: stackTrace,
        component: 'ErrorMonitoringService',
      );
    }
  }

  /// Get metrics history
  Future<List<ErrorMetrics>> getMetricsHistory({int? limit}) async {
    try {
      final historyJson = await _storageService.getString(_storageKeyErrorMetrics);
      if (historyJson == null) return [];
      
      final decoded = jsonDecode(historyJson);
      if (decoded is! List) return [];
      
      final history = decoded
          .cast<Map<String, dynamic>>()
          .map((json) => ErrorMetrics.fromJson(json))
          .toList();
      
      if (limit != null && history.length > limit) {
        return history.sublist(history.length - limit);
      }
      
      return history;
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to get metrics history: $e',
        originalError: e,
        stackTrace: stackTrace,
        component: 'ErrorMonitoringService',
      );
      return [];
    }
  }

  /// Generate error report
  Future<ErrorReport> generateErrorReport({Duration? period}) async {
    period ??= const Duration(hours: 24);
    
    try {
      final now = DateTime.now();
      final cutoff = now.subtract(period);
      final errors = _errorService.recentErrors
          .where((e) => e.timestamp.isAfter(cutoff))
          .toList();
      
      return ErrorReport(
        period: period,
        generatedAt: now,
        totalErrors: errors.length,
        errorsByType: _groupErrorsByType(errors),
        errorsBySeverity: _groupErrorsBySeverity(errors),
        errorsByComponent: _groupErrorsByComponent(errors),
        topErrors: _getTopErrors(errors),
        recommendations: _generateRecommendations(errors),
        healthScore: _currentMetrics.healthScore,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.unknown,
        'Failed to generate error report: $e',
        originalError: e,
        stackTrace: stackTrace,
        component: 'ErrorMonitoringService',
      );
      return ErrorReport.empty();
    }
  }

  /// Group errors by type
  Map<ErrorType, int> _groupErrorsByType(List<AppError> errors) {
    final grouped = <ErrorType, int>{};
    for (final error in errors) {
      grouped[error.type] = (grouped[error.type] ?? 0) + 1;
    }
    return grouped;
  }

  /// Group errors by severity
  Map<ErrorSeverity, int> _groupErrorsBySeverity(List<AppError> errors) {
    final grouped = <ErrorSeverity, int>{};
    for (final error in errors) {
      grouped[error.severity] = (grouped[error.severity] ?? 0) + 1;
    }
    return grouped;
  }

  /// Group errors by component
  Map<String, int> _groupErrorsByComponent(List<AppError> errors) {
    final grouped = <String, int>{};
    for (final error in errors) {
      final component = error.component ?? 'unknown';
      grouped[component] = (grouped[component] ?? 0) + 1;
    }
    return grouped;
  }

  /// Get top errors by frequency
  List<String> _getTopErrors(List<AppError> errors) {
    final errorCounts = <String, int>{};
    for (final error in errors) {
      final key = '${error.type.name}: ${error.message}';
      errorCounts[key] = (errorCounts[key] ?? 0) + 1;
    }
    
    final sorted = errorCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    
    return sorted.take(10).map((e) => '${e.key} (${e.value}x)').toList();
  }

  /// Generate recommendations based on error patterns
  List<String> _generateRecommendations(List<AppError> errors) {
    final recommendations = <String>[];
    
    // Check for high network error rate
    final networkErrors = errors.where((e) => e.type == ErrorType.network).length;
    if (networkErrors > errors.length * 0.3) {
      recommendations.add('High network error rate detected. Consider implementing better offline handling.');
    }
    
    // Check for database errors
    final dbErrors = errors.where((e) => e.type == ErrorType.database).length;
    if (dbErrors > 5) {
      recommendations.add('Multiple database errors detected. Consider database optimization or migration.');
    }
    
    // Check for critical errors
    final criticalErrors = errors.where((e) => e.severity == ErrorSeverity.critical).length;
    if (criticalErrors > 0) {
      recommendations.add('Critical errors detected. Immediate attention required.');
    }
    
    // Check for persistence errors
    final persistenceErrors = errors.where((e) => e.type == ErrorType.persistence).length;
    if (persistenceErrors > 10) {
      recommendations.add('High message persistence failure rate. Check storage and retry mechanisms.');
    }
    
    return recommendations;
  }

  /// Clear metrics history
  Future<void> clearMetricsHistory() async {
    try {
      await _storageService.remove(_storageKeyErrorMetrics);
      _currentMetrics = ErrorMetrics.empty();
      _metricsController.add(_currentMetrics);
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to clear metrics history: $e',
        originalError: e,
        stackTrace: stackTrace,
        component: 'ErrorMonitoringService',
      );
    }
  }

  /// Dispose resources
  void dispose() {
    _metricsTimer?.cancel();
    _metricsController.close();
  }
}

/// Error metrics data class
class ErrorMetrics {
  final DateTime timestamp;
  final int totalErrors;
  final int errors24h;
  final int errors1h;
  final int errors15m;
  final double errorRate24h;
  final double errorRate1h;
  final double errorRate15m;
  final Map<ErrorSeverity, int> severityDistribution;
  final Map<ErrorType, int> typeDistribution;
  final Map<String, int> componentDistribution;
  final Map<String, int> topErrorPatterns;
  final double healthScore;
  final int criticalErrorCount;
  final int highErrorCount;

  const ErrorMetrics({
    required this.timestamp,
    required this.totalErrors,
    required this.errors24h,
    required this.errors1h,
    required this.errors15m,
    required this.errorRate24h,
    required this.errorRate1h,
    required this.errorRate15m,
    required this.severityDistribution,
    required this.typeDistribution,
    required this.componentDistribution,
    required this.topErrorPatterns,
    required this.healthScore,
    required this.criticalErrorCount,
    required this.highErrorCount,
  });

  factory ErrorMetrics.empty() {
    return ErrorMetrics(
      timestamp: DateTime.now(),
      totalErrors: 0,
      errors24h: 0,
      errors1h: 0,
      errors15m: 0,
      errorRate24h: 0.0,
      errorRate1h: 0.0,
      errorRate15m: 0.0,
      severityDistribution: {},
      typeDistribution: {},
      componentDistribution: {},
      topErrorPatterns: {},
      healthScore: 100.0,
      criticalErrorCount: 0,
      highErrorCount: 0,
    );
  }

  ErrorMetrics addError(AppError error) {
    final newSeverityDistribution = Map<ErrorSeverity, int>.from(severityDistribution);
    newSeverityDistribution[error.severity] = (newSeverityDistribution[error.severity] ?? 0) + 1;
    
    final newTypeDistribution = Map<ErrorType, int>.from(typeDistribution);
    newTypeDistribution[error.type] = (newTypeDistribution[error.type] ?? 0) + 1;
    
    final newComponentDistribution = Map<String, int>.from(componentDistribution);
    final component = error.component ?? 'unknown';
    newComponentDistribution[component] = (newComponentDistribution[component] ?? 0) + 1;
    
    return ErrorMetrics(
      timestamp: DateTime.now(),
      totalErrors: totalErrors + 1,
      errors24h: errors24h + 1,
      errors1h: errors1h + 1,
      errors15m: errors15m + 1,
      errorRate24h: errorRate24h,
      errorRate1h: errorRate1h,
      errorRate15m: errorRate15m,
      severityDistribution: newSeverityDistribution,
      typeDistribution: newTypeDistribution,
      componentDistribution: newComponentDistribution,
      topErrorPatterns: topErrorPatterns,
      healthScore: error.severity == ErrorSeverity.critical ? healthScore - 10 : healthScore,
      criticalErrorCount: error.severity == ErrorSeverity.critical ? criticalErrorCount + 1 : criticalErrorCount,
      highErrorCount: error.severity == ErrorSeverity.high ? highErrorCount + 1 : highErrorCount,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'timestamp': timestamp.toIso8601String(),
      'totalErrors': totalErrors,
      'errors24h': errors24h,
      'errors1h': errors1h,
      'errors15m': errors15m,
      'errorRate24h': errorRate24h,
      'errorRate1h': errorRate1h,
      'errorRate15m': errorRate15m,
      'severityDistribution': severityDistribution.map((k, v) => MapEntry(k.name, v)),
      'typeDistribution': typeDistribution.map((k, v) => MapEntry(k.name, v)),
      'componentDistribution': componentDistribution,
      'topErrorPatterns': topErrorPatterns,
      'healthScore': healthScore,
      'criticalErrorCount': criticalErrorCount,
      'highErrorCount': highErrorCount,
    };
  }

  factory ErrorMetrics.fromJson(Map<String, dynamic> json) {
    return ErrorMetrics(
      timestamp: DateTime.parse(json['timestamp']),
      totalErrors: json['totalErrors'] ?? 0,
      errors24h: json['errors24h'] ?? 0,
      errors1h: json['errors1h'] ?? 0,
      errors15m: json['errors15m'] ?? 0,
      errorRate24h: (json['errorRate24h'] ?? 0.0).toDouble(),
      errorRate1h: (json['errorRate1h'] ?? 0.0).toDouble(),
      errorRate15m: (json['errorRate15m'] ?? 0.0).toDouble(),
      severityDistribution: (json['severityDistribution'] as Map<String, dynamic>? ?? {})
          .map((k, v) => MapEntry(ErrorSeverity.values.firstWhere((s) => s.name == k), v as int)),
      typeDistribution: (json['typeDistribution'] as Map<String, dynamic>? ?? {})
          .map((k, v) => MapEntry(ErrorType.values.firstWhere((t) => t.name == k), v as int)),
      componentDistribution: Map<String, int>.from(json['componentDistribution'] ?? {}),
      topErrorPatterns: Map<String, int>.from(json['topErrorPatterns'] ?? {}),
      healthScore: (json['healthScore'] ?? 100.0).toDouble(),
      criticalErrorCount: json['criticalErrorCount'] ?? 0,
      highErrorCount: json['highErrorCount'] ?? 0,
    );
  }
}

/// Error report data class
class ErrorReport {
  final Duration period;
  final DateTime generatedAt;
  final int totalErrors;
  final Map<ErrorType, int> errorsByType;
  final Map<ErrorSeverity, int> errorsBySeverity;
  final Map<String, int> errorsByComponent;
  final List<String> topErrors;
  final List<String> recommendations;
  final double healthScore;

  const ErrorReport({
    required this.period,
    required this.generatedAt,
    required this.totalErrors,
    required this.errorsByType,
    required this.errorsBySeverity,
    required this.errorsByComponent,
    required this.topErrors,
    required this.recommendations,
    required this.healthScore,
  });

  factory ErrorReport.empty() {
    return ErrorReport(
      period: const Duration(hours: 24),
      generatedAt: DateTime.now(),
      totalErrors: 0,
      errorsByType: {},
      errorsBySeverity: {},
      errorsByComponent: {},
      topErrors: [],
      recommendations: [],
      healthScore: 100.0,
    );
  }
}