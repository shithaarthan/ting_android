import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import '../models/loading_state.dart';
import '../services/error_service.dart';
import '../services/error_recovery_service.dart';
import '../services/firebase_service.dart';
import '../services/storage_service.dart';
import '../services/database_service.dart';

/// Manages the loading state during app initialization with progress tracking
class LoadingStateManager extends ChangeNotifier {
  LoadingState _currentState = LoadingState.forPhase(LoadingPhase.initializing);
  final ErrorService _errorService = ErrorService();
  final ErrorRecoveryService _recoveryService = ErrorRecoveryService();
  
  // Services that will be initialized
  final FirebaseService _firebaseService = FirebaseService();
  final StorageService _storageService = StorageService();
  final DatabaseService _databaseService = DatabaseService();
  
  // Retry tracking
  int _initializationAttempts = 0;
  static const int _maxInitializationAttempts = 3;

  /// Current loading state
  LoadingState get currentState => _currentState;

  /// Whether the loading screen should be shown
  bool get shouldShowLoadingScreen => !_currentState.isComplete;

  /// Whether initialization is complete and successful
  bool get isInitializationComplete => _currentState.isComplete;

  /// Whether there's an error in the loading process
  bool get hasError => _currentState.hasError;

  /// Initialize the entire app with coordinated loading states and error recovery
  Future<bool> initializeApp() async {
    _initializationAttempts++;
    
    try {
      _updateState(LoadingState.forPhase(LoadingPhase.initializing));
      
      // Phase 1: Initialize core services with retry
      await _initializeCoreServicesWithRetry();
      
      // Phase 2: Connect to Firebase with retry
      await _connectFirebaseWithRetry();
      
      // Phase 3: Load topics and configuration with retry
      await _loadTopicsAndConfigWithRetry();
      
      // Phase 4: Sync data and finalize with retry
      await _syncDataAndFinalizeWithRetry();
      
      // Mark as complete
      _updateState(LoadingState.completed());
      
      // Reset attempt counter on success
      _initializationAttempts = 0;
      
      return true;
    } catch (e, stackTrace) {
      _errorService.logLoadingError(
        'App initialization failed (attempt $_initializationAttempts/$_maxInitializationAttempts): $e',
        component: 'LoadingStateManager',
        context: {
          'attempt': _initializationAttempts,
          'maxAttempts': _maxInitializationAttempts,
          'phase': _currentState.phase.name,
        },
      );
      
      // Try recovery if attempts remaining
      if (_initializationAttempts < _maxInitializationAttempts) {
        _updateState(LoadingState.forPhase(
          LoadingPhase.initializing,
          customMessage: 'Retrying initialization (attempt $_initializationAttempts/$_maxInitializationAttempts)...',
        ));
        
        // Schedule retry with exponential backoff
        await Future.delayed(Duration(seconds: _initializationAttempts * 2));
        return await initializeApp();
      } else {
        _updateState(LoadingState.error('Initialization failed after $_maxInitializationAttempts attempts: ${e.toString()}'));
        return false;
      }
    }
  }

  /// Update loading progress within the current phase
  void updateProgress(double progress, String status) {
    if (_currentState.hasError) return;
    
    // Ensure progress is within bounds
    progress = progress.clamp(0.0, 1.0);
    
    _updateState(_currentState.copyWith(
      progress: progress,
      statusMessage: status,
    ));
  }

  /// Update to a specific loading phase
  void updatePhase(LoadingPhase phase, {String? customMessage}) {
    if (_currentState.hasError) return;
    
    _updateState(LoadingState.forPhase(phase, customMessage: customMessage));
  }

  /// Report an error during loading
  void reportError(String errorMessage, {LoadingPhase? phase}) {
    _updateState(LoadingState.error(errorMessage, phase: phase));
  }

  /// Reset loading state (useful for retry scenarios)
  void reset() {
    _initializationAttempts = 0;
    _updateState(LoadingState.forPhase(LoadingPhase.initializing));
  }

  /// Retry initialization with enhanced error handling
  Future<bool> retryInitialization() async {
    _errorService.logError(
      ErrorType.unknown,
      'Retrying app initialization',
      component: 'LoadingStateManager',
      severity: ErrorSeverity.low,
    );
    
    reset();
    return await initializeApp();
  }

  /// Initialize core services with retry mechanism
  Future<void> _initializeCoreServicesWithRetry() async {
    await _recoveryService.scheduleRetry(
      'core_services_init',
      () => _initializeCoreServices(),
      maxAttempts: 3,
    );
  }

  /// Initialize core services and dependencies
  Future<void> _initializeCoreServices() async {
    _updateState(LoadingState.forPhase(LoadingPhase.initializing, 
        customMessage: 'Initializing core services...'));
    
    try {
      // Simulate some initialization time for core services
      await Future.delayed(const Duration(milliseconds: 300));
      
      // Initialize database service by accessing the database getter
      // This will trigger the database initialization
      await _databaseService.database;
      
      // Small delay to show progress
      await Future.delayed(const Duration(milliseconds: 200));
      
      _errorService.logError(
        ErrorType.unknown,
        'Core services initialized successfully',
        component: 'LoadingStateManager',
        severity: ErrorSeverity.low,
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logLoadingError(
        'Core services initialization failed: $e',
        component: 'LoadingStateManager',
        context: {'phase': 'core_services'},
      );
      rethrow;
    }
  }

  /// Connect to Firebase services with retry mechanism
  Future<void> _connectFirebaseWithRetry() async {
    await _recoveryService.scheduleRetry(
      'firebase_connect',
      () => _connectFirebase(),
      maxAttempts: 3,
    );
  }

  /// Connect to Firebase services
  Future<void> _connectFirebase() async {
    _updateState(LoadingState.forPhase(LoadingPhase.connectingFirebase));
    
    try {
      // Check if we have existing configuration
      final config = await _storageService.getConfig();
      
      if (config != null) {
        // Initialize Firebase with existing config
        await _firebaseService.initialize(config);
        
        // Request permissions
        await _firebaseService.requestPermission();
        
        _updateState(LoadingState.forPhase(LoadingPhase.connectingFirebase,
            customMessage: 'Firebase connected successfully'));
        
        _errorService.logError(
          ErrorType.unknown,
          'Firebase connected successfully',
          component: 'LoadingStateManager',
          severity: ErrorSeverity.low,
          logToConsole: false,
        );
      } else {
        // No config available - this will be handled by navigation logic
        _updateState(LoadingState.forPhase(LoadingPhase.connectingFirebase,
            customMessage: 'No configuration found'));
        
        _errorService.logError(
          ErrorType.unknown,
          'No Firebase configuration found - skipping Firebase initialization',
          component: 'LoadingStateManager',
          severity: ErrorSeverity.low,
          logToConsole: false,
        );
      }
      
      await Future.delayed(const Duration(milliseconds: 300));
    } catch (e, stackTrace) {
      _errorService.logFirebaseError(
        e as FirebaseException,
        context: 'Firebase connection during app initialization',
        component: 'LoadingStateManager',
      );
      throw Exception('Firebase connection failed: $e');
    }
  }

  /// Load topics and configuration data with retry mechanism
  Future<void> _loadTopicsAndConfigWithRetry() async {
    await _recoveryService.scheduleRetry(
      'topics_config_load',
      () => _loadTopicsAndConfig(),
      maxAttempts: 3,
    );
  }

  /// Load topics and configuration data
  Future<void> _loadTopicsAndConfig() async {
    _updateState(LoadingState.forPhase(LoadingPhase.loadingTopics));
    
    try {
      // Load saved topics
      final topics = await _storageService.getTopics();
      
      if (topics.isNotEmpty) {
        // Subscribe to topics if Firebase is available
        final config = await _storageService.getConfig();
        if (config != null) {
          for (int i = 0; i < topics.length; i++) {
            final topic = topics[i];
            
            try {
              await _firebaseService.subscribeToTopic(topic);
              
              // Update progress as we subscribe to each topic
              _updateState(LoadingState.forPhase(LoadingPhase.loadingTopics,
                  customMessage: 'Loading topic: $topic'));
              
              await Future.delayed(const Duration(milliseconds: 100));
            } catch (e) {
              _errorService.logFirebaseError(
                e as FirebaseException,
                context: 'Failed to subscribe to topic: $topic',
                component: 'LoadingStateManager',
              );
              // Continue with other topics even if one fails
            }
          }
        }
        
        _errorService.logError(
          ErrorType.unknown,
          'Loaded ${topics.length} topics successfully',
          component: 'LoadingStateManager',
          severity: ErrorSeverity.low,
          logToConsole: false,
        );
      } else {
        _errorService.logError(
          ErrorType.unknown,
          'No topics found to load',
          component: 'LoadingStateManager',
          severity: ErrorSeverity.low,
          logToConsole: false,
        );
      }
      
      await Future.delayed(const Duration(milliseconds: 200));
    } catch (e, stackTrace) {
      _errorService.logLoadingError(
        'Failed to load topics and configuration: $e',
        component: 'LoadingStateManager',
        context: {'phase': 'topics_config'},
      );
      throw Exception('Failed to load topics: $e');
    }
  }

  /// Sync data and perform final initialization steps with retry mechanism
  Future<void> _syncDataAndFinalizeWithRetry() async {
    await _recoveryService.scheduleRetry(
      'data_sync_finalize',
      () => _syncDataAndFinalize(),
      maxAttempts: 2,
    );
  }

  /// Sync data and perform final initialization steps
  Future<void> _syncDataAndFinalize() async {
    _updateState(LoadingState.forPhase(LoadingPhase.syncingData));
    
    try {
      // Initialize foreground message listener if Firebase is available
      final config = await _storageService.getConfig();
      if (config != null) {
        _firebaseService.initForegroundListener(_databaseService);
        
        _updateState(LoadingState.forPhase(LoadingPhase.syncingData,
            customMessage: 'Setting up message listeners...'));
        await Future.delayed(const Duration(milliseconds: 200));
        
        _errorService.logError(
          ErrorType.unknown,
          'Message listeners initialized successfully',
          component: 'LoadingStateManager',
          severity: ErrorSeverity.low,
          logToConsole: false,
        );
      }
      
      // Perform any final setup tasks
      _updateState(LoadingState.forPhase(LoadingPhase.syncingData,
          customMessage: 'Finalizing initialization...'));
      await Future.delayed(const Duration(milliseconds: 300));
      
      _errorService.logError(
        ErrorType.unknown,
        'App initialization completed successfully',
        component: 'LoadingStateManager',
        severity: ErrorSeverity.low,
        logToConsole: false,
      );
      
    } catch (e, stackTrace) {
      _errorService.logLoadingError(
        'Data sync and finalization failed: $e',
        component: 'LoadingStateManager',
        context: {'phase': 'sync_finalize'},
      );
      throw Exception('Data sync failed: $e');
    }
  }

  /// Update the current state and notify listeners
  void _updateState(LoadingState newState) {
    _currentState = newState;
    notifyListeners();
    
    // Log state changes for debugging
    if (kDebugMode) {
      print('LoadingStateManager: ${newState.toString()}');
    }
  }

  /// Get the current configuration status for navigation decisions
  Future<bool> hasValidConfiguration() async {
    try {
      final config = await _storageService.getConfig();
      return config != null;
    } catch (e) {
      return false;
    }
  }

  /// Expose services for use by other components
  FirebaseService get firebaseService => _firebaseService;
  StorageService get storageService => _storageService;
  DatabaseService get databaseService => _databaseService;


}