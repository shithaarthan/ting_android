import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../lib/state/app_state.dart';
import '../../lib/services/loading_state_manager.dart';
import '../../lib/models/loading_state.dart';

void main() {
  group('App Initialization Integration Tests', () {
    late AppState appState;
    late LoadingStateManager loadingStateManager;

    setUp(() {
      appState = AppState();
      loadingStateManager = LoadingStateManager();
    });

    tearDown(() {
      appState.dispose();
      loadingStateManager.dispose();
    });

    testWidgets('should complete full app initialization sequence with coordinated loading states', (WidgetTester tester) async {
      // Track all loading state changes during initialization
      final List<LoadingState> stateChanges = [];
      loadingStateManager.addListener(() {
        stateChanges.add(loadingStateManager.currentState);
      });

      // Track app state changes
      final List<bool> initializationStates = [];
      appState.addListener(() {
        initializationStates.add(appState.isInitialized);
      });

      // Start coordinated initialization
      final result = await appState.initializeWithLoadingStates();

      // Verify successful initialization
      expect(result, true);
      expect(appState.isInitialized, true);
      expect(appState.shouldShowLoadingScreen, false);
      expect(loadingStateManager.isInitializationComplete, true);
      expect(loadingStateManager.hasError, false);

      // Verify we went through all expected loading phases
      final phases = stateChanges.map((state) => state.phase).toSet();
      expect(phases, contains(LoadingPhase.initializing));
      expect(phases, contains(LoadingPhase.connectingFirebase));
      expect(phases, contains(LoadingPhase.loadingTopics));
      expect(phases, contains(LoadingPhase.syncingData));
      expect(phases, contains(LoadingPhase.ready));

      // Verify final states
      final finalLoadingState = loadingStateManager.currentState;
      expect(finalLoadingState.phase, LoadingPhase.ready);
      expect(finalLoadingState.progress, 1.0);
      expect(finalLoadingState.isComplete, true);

      // Verify initialization progression
      expect(initializationStates.contains(false), true); // Started as false
      expect(initializationStates.last, true); // Ended as true
    });

    testWidgets('should handle initialization failure and recovery gracefully', (WidgetTester tester) async {
      // Force an error by disposing services before initialization
      loadingStateManager.dispose();
      
      // Attempt initialization with disposed manager
      final result = await appState.initializeWithLoadingStates();
      
      // Should handle failure gracefully
      expect(result, false);
      expect(appState.isInitialized, false);
      expect(appState.shouldShowLoadingScreen, true);
      expect(appState.errorMessage, isNotNull);

      // Test retry mechanism
      final newLoadingManager = LoadingStateManager();
      appState.loadingStateManager.dispose();
      
      // Retry initialization should work
      await appState.retryInitialization();
      
      newLoadingManager.dispose();
    });

    testWidgets('should coordinate loading states between AppState and LoadingStateManager', (WidgetTester tester) async {
      // Verify initial coordination
      expect(appState.loadingState.phase, LoadingPhase.initializing);
      expect(loadingStateManager.currentState.phase, LoadingPhase.initializing);

      // Track state synchronization
      bool statesAreSynchronized = true;
      appState.addListener(() {
        if (appState.loadingState.phase != loadingStateManager.currentState.phase) {
          statesAreSynchronized = false;
        }
      });

      // Initialize and verify states remain synchronized
      await appState.initializeWithLoadingStates();
      
      expect(statesAreSynchronized, true);
      expect(appState.loadingState.phase, loadingStateManager.currentState.phase);
    });

    testWidgets('should handle first-run initialization correctly', (WidgetTester tester) async {
      // Mock first run scenario by checking initial state
      final isFirstRun = appState.isFirstRun;
      
      // Initialize app
      await appState.initializeWithLoadingStates();
      
      // Verify first-run handling
      if (isFirstRun) {
        expect(appState.topics, isEmpty);
      }
      
      // Verify first-run manager integration
      expect(appState.firstRunManager, isNotNull);
    });

    testWidgets('should initialize all enhanced system managers during startup', (WidgetTester tester) async {
      // Initialize app
      await appState.initializeWithLoadingStates();
      
      // Verify all enhanced managers are accessible and initialized
      expect(appState.loadingStateManager, isNotNull);
      expect(appState.persistenceManager, isNotNull);
      expect(appState.notificationManager, isNotNull);
      expect(appState.unreadCountManager, isNotNull);
      expect(appState.firstRunManager, isNotNull);
      
      // Verify services are accessible
      expect(appState.firebaseService, isNotNull);
      expect(appState.databaseService, isNotNull);
      expect(appState.storageService, isNotNull);
      expect(appState.errorService, isNotNull);
    });

    testWidgets('should handle app lifecycle state changes during initialization', (WidgetTester tester) async {
      // Track lifecycle state changes
      final List<AppLifecycleState> lifecycleStates = [];
      appState.addListener(() {
        lifecycleStates.add(appState.appLifecycleState);
      });

      // Simulate app lifecycle changes during initialization
      appState.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(appState.appLifecycleState, AppLifecycleState.paused);

      appState.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(appState.appLifecycleState, AppLifecycleState.resumed);

      // Initialize app
      await appState.initializeWithLoadingStates();
      
      // Verify lifecycle handling doesn't break initialization
      expect(appState.isInitialized, true);
      expect(lifecycleStates, contains(AppLifecycleState.paused));
      expect(lifecycleStates, contains(AppLifecycleState.resumed));
    });

    testWidgets('should provide proper error recovery mechanisms', (WidgetTester tester) async {
      // Test retry initialization after failure
      loadingStateManager.reportError('Test error');
      expect(loadingStateManager.hasError, true);

      // Reset and retry
      final retryResult = await loadingStateManager.retryInitialization();
      
      // Should recover from error
      expect(retryResult, true);
      expect(loadingStateManager.hasError, false);
      expect(loadingStateManager.isInitializationComplete, true);
    });

    testWidgets('should handle concurrent initialization attempts gracefully', (WidgetTester tester) async {
      // Start multiple initialization attempts concurrently
      final futures = <Future<bool>>[];
      for (int i = 0; i < 3; i++) {
        futures.add(appState.initializeWithLoadingStates());
      }
      
      // Wait for all to complete
      final results = await Future.wait(futures);
      
      // All should succeed or handle gracefully
      expect(results.every((result) => result == true), true);
      expect(appState.isInitialized, true);
    });

    testWidgets('should maintain state consistency during initialization', (WidgetTester tester) async {
      // Track state consistency
      bool stateIsConsistent = true;
      appState.addListener(() {
        // Check that loading state and initialization state are consistent
        if (appState.isInitialized && appState.shouldShowLoadingScreen) {
          stateIsConsistent = false;
        }
      });

      // Initialize app
      await appState.initializeWithLoadingStates();
      
      // Verify state remained consistent throughout
      expect(stateIsConsistent, true);
      expect(appState.isInitialized, true);
      expect(appState.shouldShowLoadingScreen, false);
    });

    testWidgets('should integrate with Provider state management correctly', (WidgetTester tester) async {
      // Create a widget tree with Provider
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: appState),
            ChangeNotifierProvider.value(value: loadingStateManager),
          ],
          child: MaterialApp(
            home: Consumer2<AppState, LoadingStateManager>(
              builder: (context, appState, loadingManager, child) {
                return Scaffold(
                  body: Column(
                    children: [
                      Text('Initialized: ${appState.isInitialized}'),
                      Text('Loading: ${loadingManager.shouldShowLoadingScreen}'),
                      Text('Phase: ${loadingManager.currentState.phase.name}'),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );

      // Verify initial state in widget tree
      expect(find.text('Initialized: false'), findsOneWidget);
      expect(find.text('Loading: true'), findsOneWidget);

      // Initialize app
      await appState.initializeWithLoadingStates();
      await tester.pump();

      // Verify updated state in widget tree
      expect(find.text('Initialized: true'), findsOneWidget);
      expect(find.text('Loading: false'), findsOneWidget);
      expect(find.text('Phase: ready'), findsOneWidget);
    });
  });
}