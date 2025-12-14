# Design Document

## Overview

This design document outlines the technical approach for implementing UI enhancements to the Flutter message viewing app. The enhancements focus on improving logo integration, loading states, message persistence, background notifications, unread message indicators, and proper initial state management.

The design leverages the existing architecture with Provider state management, Firebase messaging, SQLite database, and terminal-themed UI components while adding new capabilities for better user experience.

## Architecture

### Current Architecture Overview
The app follows a layered architecture with:
- **Presentation Layer**: Flutter widgets with Provider for state management
- **Business Logic Layer**: Services for Firebase, Database, Storage, and Error handling
- **Data Layer**: SQLite database and secure storage for configuration

### Enhanced Architecture Components
The UI enhancements will extend the existing architecture with:
- **Loading State Manager**: Centralized loading state coordination
- **Notification Manager**: Background notification handling with app state awareness
- **Persistence Manager**: Real-time message saving coordination
- **Unread Counter Manager**: Real-time unread count tracking and updates

## Components and Interfaces

### 1. Enhanced Loading System

#### LoadingStateManager
```dart
class LoadingStateManager extends ChangeNotifier {
  bool _isInitializing;
  bool _isDataLoading;
  String _currentStatus;
  double _progress;
  
  // Methods for coordinating loading states
  Future<void> initializeApp();
  void updateProgress(double progress, String status);
  bool get shouldShowLoadingScreen;
}
```

**Responsibilities:**
- Coordinate loading states across app initialization
- Track progress of data loading operations
- Determine when to dismiss loading screen
- Provide status updates for user feedback

#### Enhanced SplashScreen
- Integrate with LoadingStateManager for dynamic progress tracking
- Display logo prominently with proper error handling
- Show animated progress indicators
- Handle initialization failures gracefully

### 2. Logo Integration System

#### LogoWidget Component
```dart
class LogoWidget extends StatelessWidget {
  final double size;
  final bool showFallback;
  final VoidCallback? onError;
  
  // Consistent logo display with fallback handling
}
```

**Features:**
- Consistent logo sizing and positioning
- Graceful fallback to app icon when logo unavailable
- Error handling and reporting
- Responsive sizing for different screen contexts

### 3. Enhanced Message Persistence

#### MessagePersistenceManager
```dart
class MessagePersistenceManager {
  final DatabaseService _databaseService;
  final StreamController<MessageEvent> _messageStream;
  
  Future<void> saveMessageImmediate(RemoteMessage message, String topic);
  Stream<MessageEvent> get messageEvents;
  Future<void> retryFailedSaves();
}
```

**Enhancements:**
- Immediate saving when app is open
- Retry mechanism for failed saves
- Real-time UI updates via streams
- Data integrity validation

### 4. Smart Notification System

#### NotificationManager
```dart
class NotificationManager {
  final AppLifecycleState _currentState;
  final FlutterLocalNotificationsPlugin _notifications;
  
  Future<void> handleIncomingMessage(RemoteMessage message);
  bool shouldShowNotification();
  Future<void> showBackgroundNotification(RemoteMessage message);
}
```

**Logic:**
- App state detection (foreground/background/closed)
- Conditional notification display
- Rich notification content with sender and preview
- Deep linking to relevant conversations

### 5. Unread Count System

#### UnreadCountManager
```dart
class UnreadCountManager extends ChangeNotifier {
  Map<String, int> _unreadCounts;
  final StorageService _storageService;
  final DatabaseService _databaseService;
  
  Future<void> updateUnreadCount(String topic);
  Future<void> markAsRead(String topic);
  int getTotalUnreadCount();
  Stream<Map<String, int>> get unreadCountStream;
}
```

**Features:**
- Real-time unread count updates
- Persistent read state tracking
- Efficient count calculations
- Badge display coordination

### 6. Initial State Management

#### FirstRunManager
```dart
class FirstRunManager {
  final StorageService _storageService;
  
  Future<bool> isFirstRun();
  Future<void> initializeEmptyState();
  Future<void> markFirstRunComplete();
}
```

**Responsibilities:**
- Detect first app installation
- Initialize empty topic list
- Provide onboarding guidance
- Set up default configurations

## Data Models

### Enhanced AppState
```dart
class AppState extends ChangeNotifier {
  // Existing properties
  List<String> _topics;
  Map<String, int> _unreadCounts;
  bool _isLoading;
  
  // New properties for UI enhancements
  LoadingState _loadingState;
  bool _isFirstRun;
  AppLifecycleState _appLifecycleState;
  
  // Enhanced methods
  Future<void> initializeWithLoadingStates();
  void handleAppLifecycleChange(AppLifecycleState state);
  Future<void> saveMessageWithPersistence(RemoteMessage message, String topic);
}
```

### LoadingState Model
```dart
enum LoadingPhase {
  initializing,
  connectingFirebase,
  loadingTopics,
  syncingData,
  ready
}

class LoadingState {
  final LoadingPhase phase;
  final double progress;
  final String statusMessage;
  final bool hasError;
  final String? errorMessage;
}
```

### MessageEvent Model
```dart
class MessageEvent {
  final String topic;
  final RemoteMessage message;
  final DateTime timestamp;
  final MessageEventType type;
}

enum MessageEventType {
  received,
  saved,
  saveFailed,
  retrySucceeded
}
```

## Error Handling

### Enhanced Error Management
- **Loading Errors**: Graceful degradation with retry options
- **Logo Loading Errors**: Automatic fallback to terminal icon
- **Persistence Errors**: Retry mechanism with user notification
- **Notification Errors**: Silent failure with logging
- **Count Calculation Errors**: Default to zero with background refresh

### Error Recovery Strategies
1. **Network Issues**: Offline mode with sync on reconnection
2. **Database Issues**: Rebuild database with data migration
3. **Storage Issues**: Reset to defaults with user confirmation
4. **Firebase Issues**: Graceful degradation to local-only mode

## Testing Strategy

### Unit Tests
- **LoadingStateManager**: State transitions and progress tracking
- **NotificationManager**: App state detection and notification logic
- **UnreadCountManager**: Count calculations and persistence
- **MessagePersistenceManager**: Save operations and retry logic

### Integration Tests
- **Loading Flow**: Complete app initialization sequence
- **Message Flow**: End-to-end message receiving and persistence
- **Notification Flow**: Background notification triggering
- **State Synchronization**: Cross-component state consistency

### Widget Tests
- **Enhanced SplashScreen**: Loading states and error handling
- **LogoWidget**: Display and fallback behavior
- **UnreadBadges**: Count display and updates
- **EmptyState**: First-run experience

### Performance Tests
- **Database Operations**: Message saving and count queries
- **Memory Usage**: State management efficiency
- **Battery Impact**: Background notification handling
- **Startup Time**: Loading sequence optimization

## Implementation Considerations

### State Management
- Extend existing Provider pattern for new managers
- Maintain single source of truth for app state
- Use streams for real-time updates
- Implement proper disposal for memory management

### Database Optimization
- Add indexes for unread count queries
- Implement batch operations for multiple messages
- Use transactions for data consistency
- Regular cleanup of old messages

### Notification Permissions
- Request permissions at appropriate times
- Handle permission denial gracefully
- Provide clear explanation of notification benefits
- Respect user notification preferences

### Performance Optimization
- Lazy loading of non-critical components
- Efficient unread count calculations
- Minimal UI updates during loading
- Background processing for heavy operations

### Accessibility
- Proper semantic labels for loading states
- Screen reader support for unread counts
- High contrast support for badges
- Keyboard navigation for all interactive elements

### Platform Considerations
- Android notification channels and importance
- iOS notification authorization and categories
- Platform-specific loading indicators
- Native splash screen integration

## Migration Strategy

### Existing Data Compatibility
- Maintain backward compatibility with current database schema
- Migrate existing topics to new unread tracking system
- Preserve user configurations and preferences
- Handle version upgrades gracefully

### Rollout Plan
1. **Phase 1**: Enhanced loading and logo integration
2. **Phase 2**: Message persistence improvements
3. **Phase 3**: Smart notification system
4. **Phase 4**: Unread count system
5. **Phase 5**: First-run experience optimization

### Rollback Considerations
- Feature flags for new functionality
- Database schema versioning
- Configuration backup and restore
- Graceful degradation to previous behavior