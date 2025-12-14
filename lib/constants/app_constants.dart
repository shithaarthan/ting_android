class AppConstants {
  // App Info
  static const String appName = 'Ting';
  static const String appVersion = '1.0.0';
  
  // Firebase
  static const String firebaseChannelId = 'ting_channel_id';
  static const String firebaseChannelName = 'Ting Notifications';
  static const String firebaseChannelDescription = 'Notifications for Ting Terminal';
  
  // Database
  static const String databaseName = 'ting_messages.db';
  static const int databaseVersion = 3;
  
  // Animation Durations
  static const Duration splashDuration = Duration(seconds: 3);
  static const Duration snackBarDuration = Duration(seconds: 3);
  static const Duration scrollAnimationDuration = Duration(milliseconds: 300);
  
  // UI Constants
  static const double defaultPadding = 16.0;
  static const double smallPadding = 8.0;
  static const double largePadding = 24.0;
  static const double touchTargetMin = 44.0;
  static const double borderRadius = 4.0;
  
  // Default Topics
  static const List<String> defaultTopics = [
    'general',
    'announcements', 
    'alerts',
    'random',
    'dev-talk'
  ];
  
  // Storage Keys
  static const String storageKeyConfig = 'firebase_config';
  static const String storageKeyTopics = 'topics_list';
  static const String storageKeyLastRead = 'last_read_';
  static const String storageKeyFirstRun = 'app_first_run_completed';
  
  // Error Messages
  static const String errorInvalidConfig = 'Invalid Firebase configuration';
  static const String errorNetworkFailed = 'Network connection failed';
  static const String errorPermissionDenied = 'Permission denied';
  static const String errorDatabaseError = 'Database operation failed';
  static const String errorUnknown = 'An unknown error occurred';
  static const String errorLoadingFailed = 'App initialization failed';
  static const String errorNotificationFailed = 'Notification system error';
  static const String errorPersistenceFailed = 'Message saving failed';
  static const String errorUnreadCountFailed = 'Unread count calculation failed';
  static const String errorRecoveryFailed = 'Error recovery failed';
  static const String errorMonitoringFailed = 'Error monitoring failed';
  
  // Success Messages
  static const String successConfigSaved = 'Configuration saved successfully';
  static const String successTopicAdded = 'Topic added successfully';
  static const String successMessageSent = 'Message sent successfully';
  static const String successRecoveryCompleted = 'Recovery completed successfully';
  static const String successRetrySucceeded = 'Retry operation succeeded';
  
  // Recovery Messages
  static const String recoveryRetrying = 'Retrying operation...';
  static const String recoveryRefreshing = 'Refreshing data...';
  static const String recoveryRestarting = 'Restarting component...';
  static const String recoveryReconfiguring = 'Reconfiguring system...';
  static const String recoveryManualRequired = 'Manual intervention required';
  
  // Loading States
  static const String loadingInitializing = '> INITIALIZING NEURAL UPLINK...';
  static const String loadingConnecting = '> CONNECTING TO NETWORK...';
  static const String loadingSyncing = '> SYNCHRONIZING DATA...';
  static const String loadingScanning = '> SCANNING FOR CONFIG...';
  static const String loadingWaiting = 'STATUS: WAITING_FOR_INPUT...';
}
