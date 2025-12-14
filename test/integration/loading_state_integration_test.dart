import 'package:flutter_test/flutter_test.dart';
import 'package:ting/services/loading_state_manager.dart';
import 'package:ting/models/loading_state.dart';

void main() {
  group('LoadingStateManager Integration Tests', () {
    late LoadingStateManager loadingStateManager;

    setUp(() {
      loadingStateManager = LoadingStateManager();
    });

    tearDown(() {
      loadingStateManager.dispose();
    });

    testWidgets('should complete full initialization sequence', (WidgetTester tester) async {
      // Track state changes
      final List<LoadingState> stateChanges = [];
      loadingStateManager.addListener(() {
        stateChanges.add(loadingStateManager.currentState);
      });

      // Start initialization
      final result = await loadingStateManager.initializeApp();

      // Verify successful initialization
      expect(result, true);
      expect(loadingStateManager.isInitializationComplete, true);
      expect(loadingStateManager.hasError, false);
      expect(loadingStateManager.shouldShowLoadingScreen, false);

      // Verify we went through all expected phases
      final phases = stateChanges.map((state) => state.phase).toSet();
      expect(phases, contains(LoadingPhase.initializing));
      expect(phases, contains(LoadingPhase.connectingFirebase));
      expect(phases, contains(LoadingPhase.loadingTopics));
      expect(phases, contains(LoadingPhase.syncingData));
      expect(phases, contains(LoadingPhase.ready));

      // Verify final state
      final finalState = loadingStateManager.currentState;
      expect(finalState.phase, LoadingPhase.ready);
      expect(finalState.progress, 1.0);
      expect(finalState.isComplete, true);
    });

    testWidgets('should handle configuration check correctly', (WidgetTester tester) async {
      // Test configuration availability
      final hasConfig = await loadingStateManager.hasValidConfiguration();
      
      // This should not throw an error
      expect(hasConfig, isA<bool>());
    });

    testWidgets('should provide access to services', (WidgetTester tester) async {
      // Verify services are accessible
      expect(loadingStateManager.firebaseService, isNotNull);
      expect(loadingStateManager.storageService, isNotNull);
      expect(loadingStateManager.databaseService, isNotNull);
    });

    testWidgets('should handle multiple initialization attempts gracefully', (WidgetTester tester) async {
      // First initialization
      final result1 = await loadingStateManager.initializeApp();
      expect(result1, true);

      // Reset and try again
      loadingStateManager.reset();
      final result2 = await loadingStateManager.initializeApp();
      expect(result2, true);
      
      expect(loadingStateManager.isInitializationComplete, true);
    });
  });
}