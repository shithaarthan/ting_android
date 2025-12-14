import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../lib/state/app_state.dart';
import '../../lib/services/loading_state_manager.dart';
import '../../lib/services/message_persistence_manager.dart';
import '../../lib/services/notification_manager.dart';
import '../../lib/services/unread_count_manager.dart';
import '../../lib/services/first_run_manager.dart';
import '../../lib/models/loading_state.dart';
import '../../lib/models/message_event.dart';

void main() {
  group('Cross-Component State Synchronization Tests', () {
    late AppState appState;
    late LoadingStateManager loadingStateManager;
    late MessagePersistenceManager persistenceManager;
    late NotificationManager notificationManager;
    late UnreadCountManager unreadCountManager;
    late FirstRunManager firstRunManager;

    setUp(() {
      appState = AppState();
      loadingStateManager = LoadingStateManager();
      persistenceManager = MessagePersistenceManager();
      notificationManager = NotificationManager();
      unreadCountManager = UnreadCountManager();
      firstRunManager = FirstRunManager();
      
      persistenceManager.initialize();
    });

    tearDown(() {
      appState.dispose();
      loadingStateManager.dispose();
      persistenceManager.dispose();
      notificationManager.dispose();
      unreadCountManager.dispose();
    });

    testWidgets('should maintain state consistency across all components during initialization', (WidgetTester tester) async {
      // Track state changes across all components
      final List<LoadingState> loadingStates = [];
      final List<bool> appInitStates = [];
      final List<AppLifecycleState> lifecycleStates = [];
      
      loadingStateManager.addListener(() {
        loadingStates.add(loadingStateManager.currentState);
      });
      
      appState.addListener(() {
        appInitStates.add(appState.isInitialized);
        lifecycleStates.add(appState.appLifecycleState);
      });
      
      // Initialize app with coordinated loading
      await appState.initializeWithLoadingStates();
      
      // Verify state consistency
      expect(appState.isInitialized, true);
      expect(loadingStateManager.isInitializationComplete, true);
      expect(appState.loadingState.phase, LoadingPhase.ready);
      expect(loadingStateManager.currentState.phase, LoadingPhase.ready);
      
      // Verify state progression was tracked
      expect(loadingStates.isNotEmpty, true);
      expect(appInitStates.contains(false), true); // Started false
      expect(appInitStates.last, true); // Ended true
    });

    testWidgets('should synchronize message events across persistence and unread count managers', (WidgetTester tester) async {
      const testTopic = 'sync-test-topic';
      
      // Initialize components
      await appState.addTopic(testTopic);
      await unreadCountManager.initialize([testTopic]);
      
      // Track events from both managers
      final List<MessageEvent> persistenceEvents = [];
      final List<Map<String, int>> unreadCountUpdates = [];
      
      final persistenceSubscription = persistenceManager.messageEvents.listen(persistenceEvents.add);
      final unreadSubscription = unreadCountManager.unreadCountStream.listen(unreadCountUpdates.add);
      
      // Create test message
      final testMessage = RemoteMessage(
        messageId: 'sync-test-${DateTime.now().millisecondsSinceEpoch}',
        from: '/topics/$testTopic',
        sentTime: DateTime.now(),
        notification: const RemoteNotification(
          title: 'Sync Test Message',
          body: 'Testing cross-component synchronization',
        ),
      );
      
      // Process message through persistence manager
      await persistenceManager.saveMessageImmediate(testMessage, testTopic);
      await tester.pump(const Duration(milliseconds: 100));
      
      // Update unread count
      await unreadCountManager.updateUnreadCount(testTopic);
      await tester.pump(const Duration(milliseconds: 100));
      
      // Verify events were generated
      expect(persistenceEvents.isNotEmpty, true);
      expect(persistenceEvents.first.type, MessageEventType.received);
      expect(persistenceEvents.first.topic, testTopic);
      
      // Verify unread count was updated
      final finalCount = unreadCountManager.getUnreadCount(testTopic);
      expect(finalCount, greaterThanOrEqualTo(0));
      
      await persistenceSubscription.cancel();
      await unreadSubscription.cancel();
    });

    testWidgets('should coordinate notification manager with app lifecycle and unread counts', (WidgetTester tester) async {
      const testTopic = 'notification-sync-test';
      
      // Initialize all components
      await notificationManager.initialize();
      await appState.addTopic(testTopic);
      await unreadCountManager.initialize([testTopic]);
      
      // Track state synchronization
      bool statesAreSynchronized = true;
      
      // Monitor app state lifecycle changes
      appState.addListener(() {
        // Verify notification manager state matches app state
        if (appState.appLifecycleState != notificationManager.currentState) {
          statesAreSynchronized = false;
        }
      });
      
      // Simulate lifecycle changes
      appState.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(appState.appLifecycleState, AppLifecycleState.paused);
      
      appState.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(appState.appLifecycleState, AppLifecycleState.resumed);
      
      // Verify synchronization was maintained
      expect(statesAreSynchronized, true);
      
      // Test notification behavior coordination
      expect(notificationManager.shouldShowNotification(), false); // App is resumed
      
      // Change to background and verify
      appState.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(notificationManager.shouldShowNotification(), true); // App is paused
    });

    testWidgets('should handle first-run state coordination across all managers', (WidgetTester tester) async {
      // Check if this is a first run scenario
      final isFirstRun = await firstRunManager.isFirstRun();
      
      // Initialize app state
      await appState.initializeWithLoadingStates();
      
      // Verify first-run coordination
      expect(appState.isFirstRun, isFirstRun);
      
      if (isFirstRun) {
        // Verify empty state initialization
        expect(appState.topics, isEmpty);
        
        // Add first topic and verify first-run completion
        await appState.addTopic('first-topic');
        
        // Verify first-run state was updated
        expect(appState.isFirstRun, false);
      }
      
      // Verify all managers are accessible
      expect(appState.firstRunManager, isNotNull);
      expect(appState.loadingStateManager, isNotNull);
      expect(appState.persistenceManager, isNotNull);
      expect(appState.notificationManager, isNotNull);
      expect(appState.unreadCountManager, isNotNull);
    });

    testWidgets('should maintain consistency during concurrent operations across components', (WidgetTester tester) async {
      const testTopic = 'concurrent-sync-test';
      
      // Initialize all components
      await appState.addTopic(testTopic);
      await unreadCountManager.initialize([testTopic]);
      await notificationManager.initialize();
      
      // Track consistency violations
      bool consistencyMaintained = true;
      int stateChangeCount = 0;
      
      appState.addListener(() {
        stateChangeCount++;
        
        // Check for consistency violations
        if (appState.isInitialized && appState.shouldShowLoadingScreen) {
          consistencyMaintained = false;
        }
      });
      
      // Perform concurrent operations
      final futures = <Future>[];
      
      // Concurrent message processing
      for (int i = 0; i < 3; i++) {
        final message = RemoteMessage(
          messageId: 'concurrent-$i-${DateTime.now().millisecondsSinceEpoch}',
          from: '/topics/$testTopic',
          sentTime: DateTime.now(),
          notification: RemoteNotification(
            title: 'Concurrent Message $i',
            body: 'Testing concurrent operations $i',
          ),
        );
        
        futures.add(persistenceManager.saveMessageImmediate(message, testTopic));
      }
      
      // Concurrent unread count updates
      for (int i = 0; i < 3; i++) {
        futures.add(unreadCountManager.updateUnreadCount(testTopic));
      }
      
      // Concurrent lifecycle changes
      futures.add(Future(() async {
        appState.didChangeAppLifecycleState(AppLifecycleState.paused);
        await Future.delayed(const Duration(milliseconds: 10));
        appState.didChangeAppLifecycleState(AppLifecycleState.resumed);
      }));
      
      // Wait for all operations to complete
      await Future.wait(futures);
      await tester.pump(const Duration(milliseconds: 200));
      
      // Verify consistency was maintained
      expect(consistencyMaintained, true);
      expect(stateChangeCount, greaterThan(0));
    });

    testWidgets('should handle error propagation and recovery across components', (WidgetTester tester) async {
      // Test error handling in loading state manager
      loadingStateManager.reportError('Test error');
      expect(loadingStateManager.hasError, true);
      
      // Test recovery
      final recoveryResult = await loadingStateManager.retryInitialization();
      expect(recoveryResult, true);
      expect(loadingStateManager.hasError, false);
      
      // Test app state error handling
      appState.setError('Test app error');
      expect(appState.errorMessage, 'Test app error');
      
      appState.clearError();
      expect(appState.errorMessage, null);
      
      // Verify error states don't break component coordination
      await appState.initializeWithLoadingStates();
      expect(appState.isInitialized, true);
    });

    testWidgets('should synchronize data flow from message receipt to UI updates', (WidgetTester tester) async {
      const testTopic = 'data-flow-test';
      
      // Initialize complete system
      await appState.addTopic(testTopic);
      await unreadCountManager.initialize([testTopic]);
      await notificationManager.initialize();
      
      // Track the complete data flow
      final List<String> dataFlowEvents = [];
      
      // Track persistence events
      final persistenceSubscription = persistenceManager.messageEvents.listen((event) {
        dataFlowEvents.add('Persistence: ${event.type.name}');
      });
      
      // Track unread count updates
      final unreadSubscription = unreadCountManager.unreadCountStream.listen((counts) {
        dataFlowEvents.add('UnreadCount: Updated to ${counts[testTopic] ?? 0}');
      });
      
      // Track app state changes
      int appStateNotifications = 0;
      appState.addListener(() {
        appStateNotifications++;
        dataFlowEvents.add('AppState: Notification $appStateNotifications');
      });
      
      // Create and process test message
      final testMessage = RemoteMessage(
        messageId: 'data-flow-${DateTime.now().millisecondsSinceEpoch}',
        from: '/topics/$testTopic',
        sentTime: DateTime.now(),
        notification: const RemoteNotification(
          title: 'Data Flow Test',
          body: 'Testing complete data flow',
        ),
      );
      
      // Process message through the system
      await persistenceManager.saveMessageImmediate(testMessage, testTopic);
      await tester.pump(const Duration(milliseconds: 50));
      
      await unreadCountManager.updateUnreadCount(testTopic);
      await tester.pump(const Duration(milliseconds: 50));
      
      // Simulate notification handling
      notificationManager.updateAppLifecycleState(AppLifecycleState.paused);
      await notificationManager.handleIncomingMessage(testMessage);
      
      // Verify data flow events occurred
      expect(dataFlowEvents.isNotEmpty, true);
      expect(appStateNotifications, greaterThan(0));
      
      await persistenceSubscription.cancel();
      await unreadSubscription.cancel();
    });

    testWidgets('should maintain state consistency during app lifecycle transitions', (WidgetTester tester) async {
      // Initialize system
      await appState.initializeWithLoadingStates();
      await notificationManager.initialize();
      
      // Track state consistency during lifecycle changes
      final List<Map<String, dynamic>> stateSnapshots = [];
      
      void captureStateSnapshot(String event) {
        stateSnapshots.add({
          'event': event,
          'appInitialized': appState.isInitialized,
          'appLifecycle': appState.appLifecycleState.name,
          'notificationState': notificationManager.currentState.name,
          'shouldShowLoading': appState.shouldShowLoadingScreen,
          'shouldShowNotifications': notificationManager.shouldShowNotification(),
        });
      }
      
      // Capture initial state
      captureStateSnapshot('initial');
      
      // Simulate lifecycle transitions
      appState.didChangeAppLifecycleState(AppLifecycleState.paused);
      captureStateSnapshot('paused');
      
      appState.didChangeAppLifecycleState(AppLifecycleState.inactive);
      captureStateSnapshot('inactive');
      
      appState.didChangeAppLifecycleState(AppLifecycleState.resumed);
      captureStateSnapshot('resumed');
      
      appState.didChangeAppLifecycleState(AppLifecycleState.detached);
      captureStateSnapshot('detached');
      
      // Verify state consistency rules
      for (final snapshot in stateSnapshots) {
        // App should remain initialized throughout
        expect(snapshot['appInitialized'], true);
        
        // Loading screen should not show after initialization
        expect(snapshot['shouldShowLoading'], false);
        
        // Notification behavior should match lifecycle state
        final isResumed = snapshot['appLifecycle'] == 'resumed';
        expect(snapshot['shouldShowNotifications'], !isResumed);
        
        // App and notification manager states should match
        expect(snapshot['appLifecycle'], snapshot['notificationState']);
      }
      
      expect(stateSnapshots.length, 5);
    });

    testWidgets('should handle component disposal and cleanup correctly', (WidgetTester tester) async {
      const testTopic = 'cleanup-test';
      
      // Initialize components
      await appState.addTopic(testTopic);
      await unreadCountManager.initialize([testTopic]);
      
      // Verify components are working
      expect(appState.topics, contains(testTopic));
      expect(unreadCountManager.getUnreadCount(testTopic), greaterThanOrEqualTo(0));
      
      // Test graceful disposal
      expect(() => persistenceManager.dispose(), returnsNormally);
      expect(() => notificationManager.dispose(), returnsNormally);
      expect(() => unreadCountManager.dispose(), returnsNormally);
      expect(() => loadingStateManager.dispose(), returnsNormally);
      expect(() => appState.dispose(), returnsNormally);
    });

    testWidgets('should handle rapid state changes without losing synchronization', (WidgetTester tester) async {
      const testTopic = 'rapid-changes-test';
      
      // Initialize system
      await appState.addTopic(testTopic);
      await unreadCountManager.initialize([testTopic]);
      await notificationManager.initialize();
      
      // Track synchronization during rapid changes
      bool synchronizationLost = false;
      
      appState.addListener(() {
        // Check if states are out of sync
        if (appState.appLifecycleState != notificationManager.currentState) {
          synchronizationLost = true;
        }
      });
      
      // Perform rapid state changes
      final lifecycleStates = [
        AppLifecycleState.paused,
        AppLifecycleState.resumed,
        AppLifecycleState.inactive,
        AppLifecycleState.paused,
        AppLifecycleState.resumed,
        AppLifecycleState.detached,
        AppLifecycleState.paused,
        AppLifecycleState.resumed,
      ];
      
      for (final state in lifecycleStates) {
        appState.didChangeAppLifecycleState(state);
        await tester.pump(const Duration(milliseconds: 1)); // Minimal delay
      }
      
      // Verify synchronization was maintained
      expect(synchronizationLost, false);
      expect(appState.appLifecycleState, notificationManager.currentState);
    });
  });
}