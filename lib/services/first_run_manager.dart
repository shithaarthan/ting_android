import 'package:flutter/foundation.dart';
import 'storage_service.dart';
import 'error_service.dart';

/// Manages first-run experience for new app installations
/// 
/// This service detects when the app is being run for the first time
/// and ensures proper initialization of empty state for new users.
class FirstRunManager {
  
  final StorageService _storageService = StorageService();
  final ErrorService _errorService = ErrorService();

  /// Checks if this is the first time the app is being run
  /// 
  /// Returns true if this is a new installation, false if the app
  /// has been run before and first-run setup is complete.
  Future<bool> isFirstRun() async {
    try {
      // Check if first run completion flag exists in storage
      final firstRunCompleted = await _storageService.getFirstRunCompleted();
      
      // If flag doesn't exist or is false, this is a first run
      final isFirst = !firstRunCompleted;
      
      _errorService.logError(
        ErrorType.unknown,
        'First run check: ${isFirst ? "First installation" : "Returning user"}',
        logToConsole: false,
      );
      
      return isFirst;
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to check first run status: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      
      // Default to first run if we can't determine status
      // This ensures new users get proper empty state experience
      return true;
    }
  }

  /// Initializes empty state for first-run users
  /// 
  /// This method ensures that new installations start with:
  /// - Empty topic list (no pre-populated topics)
  /// - Clean storage state
  /// - Proper initial configuration
  Future<void> initializeEmptyState() async {
    try {
      _errorService.logError(
        ErrorType.unknown,
        'Initializing empty state for first-run user',
        logToConsole: false,
      );

      // Ensure topics list is empty for new installations
      // This overrides any default topics that might be set elsewhere
      await _storageService.saveTopics([]);
      
      // Clear any existing data that might interfere with clean start
      await _clearExistingUserData();
      
      _errorService.logError(
        ErrorType.unknown,
        'Empty state initialization completed successfully',
        logToConsole: false,
      );
      
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to initialize empty state: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  /// Marks the first run as complete
  /// 
  /// This should be called after the user has successfully:
  /// - Viewed the empty state
  /// - Understood how to create their first topic
  /// - Completed initial app setup
  Future<void> markFirstRunComplete() async {
    try {
      await _storageService.setFirstRunCompleted(true);
      
      _errorService.logError(
        ErrorType.unknown,
        'First run marked as complete',
        logToConsole: false,
      );
      
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to mark first run as complete: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  /// Clears existing user data that might interfere with first-run experience
  /// 
  /// This ensures new users start with a completely clean slate
  Future<void> _clearExistingUserData() async {
    try {
      // Clear any existing read timestamps
      // (These might exist from previous installations or testing)
      await _storageService.clearAllReadTimes();
      
      // Note: We don't clear Firebase config here as it might be needed
      // for the user to connect. Only clear topic-related data.
      
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to clear existing user data: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      // Don't rethrow here - this is cleanup, not critical for first run
    }
  }

  /// Resets the app to first-run state (for testing or troubleshooting)
  /// 
  /// This method is primarily for development and testing purposes.
  /// It resets the app to behave as if it's a fresh installation.
  @visibleForTesting
  Future<void> resetToFirstRun() async {
    try {
      await _storageService.setFirstRunCompleted(false);
      await initializeEmptyState();
      
      _errorService.logError(
        ErrorType.unknown,
        'App reset to first-run state',
        logToConsole: false,
      );
      
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to reset to first run: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  /// Gets helpful guidance text for new users
  /// 
  /// Returns contextual help text that explains how to get started
  /// with the app for first-time users.
  String getFirstRunGuidanceText() {
    return '''Welcome to Ting! 

To get started:
• Tap the + button to create your first topic
• Topics help organize your messages (e.g., "general", "alerts")
• Once created, you'll receive messages for that topic
• Long press any topic to delete it

Your message history is saved locally and synced in real-time.''';
  }

  /// Gets the primary action text for first-run users
  String getFirstRunActionText() {
    return 'CREATE FIRST TOPIC';
  }

  /// Gets the empty state title for first-run users
  String getFirstRunTitle() {
    return 'Welcome to Ting';
  }

  /// Gets the empty state subtitle for first-run users  
  String getFirstRunSubtitle() {
    return 'Create your first topic to start receiving messages';
  }
}