import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../services/firebase_service.dart';
import '../services/storage_service.dart';
import '../services/database_service.dart';
import '../services/error_service.dart';
import '../services/unread_count_manager.dart';
import '../services/first_run_manager.dart';
import '../constants/app_constants.dart';
import '../models/loading_state.dart';
import 'package:firebase_core/firebase_core.dart';

class AppState extends ChangeNotifier {
  // Services
  final FirebaseService _firebaseService = FirebaseService();
  final StorageService _storageService = StorageService();
  final ErrorService _errorService = ErrorService();
  final UnreadCountManager _unreadCountManager = UnreadCountManager();
  final FirstRunManager _firstRunManager = FirstRunManager();

  // State variables
  List<String> _topics = [];
  String? _errorMessage;
  bool _isLoading = false;
  bool _isInitialized = false;
  bool _isFirstRun = false;
  LoadingState _loadingState = LoadingState.forPhase(LoadingPhase.initializing);

  // Getters
  List<String> get topics => List.unmodifiable(_topics);
  String? get errorMessage => _errorMessage;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  bool get isFirstRun => _isFirstRun;
  LoadingState get loadingState => _loadingState;
  Map<String, int> get unreadCounts => _unreadCountManager.unreadCounts;
  FirstRunManager get firstRunManager => _firstRunManager;
  
// Service getters
  StorageService get storageService => _storageService;
  DatabaseService get databaseService => DatabaseService();
  UnreadCountManager get unreadCountManager => _unreadCountManager;

  // Setters
  void setError(String message) {
    _errorMessage = message;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setLoadingState(LoadingState state) {
    _loadingState = state;
    notifyListeners();
  }

  // Methods
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      _setLoadingState(LoadingState.forPhase(LoadingPhase.initializing));
      clearError();

      // Load topics from storage
      _topics = await _storageService.getTopics();
      
      // Check if this is first run
      _isFirstRun = !(await _storageService.getFirstRunCompleted());
      
      // Initialize unread counts
      await _unreadCountManager.initialize(_topics);
      
      _isInitialized = true;
      _setLoadingState(LoadingState.completed());
      
      _errorService.logError(
        ErrorType.unknown,
        'AppState initialized successfully',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.unknown,
        'Failed to initialize AppState: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      setError('Failed to initialize app state');
      _setLoadingState(LoadingState.error('Failed to initialize'));
    }
  }

  Future<void> addTopic(String topicName) async {
    try {
      if (topicName.trim().isEmpty) {
        _errorService.logValidationError('Topic name cannot be empty');
        setError('Topic name cannot be empty');
        return;
      }
      
      if (_topics.contains(topicName.trim())) {
        _errorService.logValidationError('Topic "$topicName" already exists');
        setError('Topic "$topicName" already exists');
        return;
      }
      
      setLoading(true);
      clearError();
      
      final topic = topicName.trim();
      
// First, try to subscribe to Firebase (this might fail)
      bool firebaseSuccess = false;
      try {
        await _firebaseService.subscribeToTopic(topic);
        firebaseSuccess = true;
      } catch (e) {
        _errorService.logFirebaseError(
          e as FirebaseException,
          context: 'Failed to subscribe to topic during creation: $topic',
        );
        // Continue anyway - topic can still be created locally
      }
      
      // Only add to UI and save if Firebase subscription attempt is made
      // (even if it failed, we allow local topic creation)
      _topics.add(topic);
      notifyListeners();
      
      // Save to storage
      await _storageService.saveTopics(_topics);
      
      // Add topic to unread count manager
      await _unreadCountManager.addTopic(topic);
      
      // Mark first run as complete when user adds their first topic
      if (_isFirstRun && _topics.length == 1) {
        await _storageService.setFirstRunCompleted(true);
        _isFirstRun = false;
        
        // Ensure initialization is marked complete if not already
        if (!_isInitialized) {
          _isInitialized = true;
          _loadingState = LoadingState.completed();
        }
        
        _errorService.logError(
          ErrorType.unknown,
          'First run completed: user added their first topic',
          logToConsole: false,
        );
      }
      
      // Show appropriate message based on Firebase success
      if (firebaseSuccess) {
        _errorService.logError(
          ErrorType.unknown,
          AppConstants.successTopicAdded,
          logToConsole: false,
        );
      } else {
        _errorService.logError(
          ErrorType.unknown,
          'Topic "$topicName" created locally (Firebase subscription failed)',
          logToConsole: false,
        );
      }
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.unknown,
        'Failed to add topic: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      setError('Failed to add topic');
      
      // Revert the addition only if it was added
      final topic = topicName.trim();
      if (_topics.contains(topic)) {
        _topics.remove(topic);
        notifyListeners();
      }
    } finally {
      setLoading(false);
    }
  }

  Future<void> deleteTopic(String topic) async {
    try {
      setLoading(true);
      clearError();
      
// Unsubscribe from Firebase topic
      try {
        await _firebaseService.unsubscribeFromTopic(topic);
      } catch (e) {
        _errorService.logFirebaseError(
          e as FirebaseException,
          context: 'Failed to unsubscribe from topic: $topic',
        );
        // Continue anyway - we still want to remove it locally
      }
      
      // Remove from local list
      _topics.remove(topic);
      notifyListeners();
      
      // Save to storage
      await _storageService.saveTopics(_topics);
      
      // Remove from unread count manager
      await _unreadCountManager.removeTopic(topic);
      
      _errorService.logError(
        ErrorType.unknown,
        'Topic "$topic" deleted successfully',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.unknown,
        'Failed to delete topic: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      setError('Failed to delete topic');
    } finally {
      setLoading(false);
    }
  }

  Future<void> refreshUnreadCounts() async {
    try {
      await _unreadCountManager.refreshAllCounts();
      notifyListeners();
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.unknown,
        'Failed to refresh unread counts: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> disconnectAll() async {
    try {
      setLoading(true);
      clearError();
      
// Unsubscribe from all Firebase topics
      for (final topic in _topics) {
        try {
          await _firebaseService.unsubscribeFromTopic(topic);
        } catch (e) {
          _errorService.logFirebaseError(
            e as FirebaseException,
            context: 'Failed to unsubscribe from topic: $topic',
          );
          // Continue with other topics
        }
      }
      
      // Clear local topics
      _topics.clear();
      notifyListeners();
      
      // Save to storage
      await _storageService.saveTopics(_topics);
      
      // Clear unread counts
      // Note: UnreadCountManager doesn't have a clearAll method, so we'll reset each topic
      for (final topic in _topics) {
        await _unreadCountManager.removeTopic(topic);
      }
      
      _errorService.logError(
        ErrorType.unknown,
        'All topics disconnected successfully',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.unknown,
        'Failed to disconnect all topics: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      setError('Failed to disconnect all topics');
    } finally {
      setLoading(false);
    }
  }
}
