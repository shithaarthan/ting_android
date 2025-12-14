import 'package:flutter_test/flutter_test.dart';
import 'package:ting/services/loading_state_manager.dart';
import 'package:ting/models/loading_state.dart';

void main() {
  group('LoadingStateManager', () {
    late LoadingStateManager loadingStateManager;

    setUp(() {
      loadingStateManager = LoadingStateManager();
    });

    tearDown(() {
      loadingStateManager.dispose();
    });

    test('should initialize with initializing phase', () {
      expect(loadingStateManager.currentState.phase, LoadingPhase.initializing);
      expect(loadingStateManager.shouldShowLoadingScreen, true);
      expect(loadingStateManager.isInitializationComplete, false);
      expect(loadingStateManager.hasError, false);
    });

    test('should update progress correctly', () {
      const testProgress = 0.5;
      const testStatus = 'Test status';
      
      loadingStateManager.updateProgress(testProgress, testStatus);
      
      expect(loadingStateManager.currentState.progress, testProgress);
      expect(loadingStateManager.currentState.statusMessage, testStatus);
    });

    test('should clamp progress values to valid range', () {
      // Test progress above 1.0
      loadingStateManager.updateProgress(1.5, 'Over 100%');
      expect(loadingStateManager.currentState.progress, 1.0);
      
      // Test progress below 0.0
      loadingStateManager.updateProgress(-0.5, 'Below 0%');
      expect(loadingStateManager.currentState.progress, 0.0);
    });

    test('should update phase correctly', () {
      loadingStateManager.updatePhase(LoadingPhase.connectingFirebase);
      
      expect(loadingStateManager.currentState.phase, LoadingPhase.connectingFirebase);
      expect(loadingStateManager.currentState.statusMessage, LoadingPhase.connectingFirebase.displayText);
    });

    test('should update phase with custom message', () {
      const customMessage = 'Custom loading message';
      loadingStateManager.updatePhase(LoadingPhase.loadingTopics, customMessage: customMessage);
      
      expect(loadingStateManager.currentState.phase, LoadingPhase.loadingTopics);
      expect(loadingStateManager.currentState.statusMessage, customMessage);
    });

    test('should report error correctly', () {
      const errorMessage = 'Test error message';
      loadingStateManager.reportError(errorMessage);
      
      expect(loadingStateManager.currentState.hasError, true);
      expect(loadingStateManager.currentState.errorMessage, errorMessage);
      expect(loadingStateManager.hasError, true);
    });

    test('should not update progress when in error state', () {
      const errorMessage = 'Test error';
      loadingStateManager.reportError(errorMessage);
      
      final initialProgress = loadingStateManager.currentState.progress;
      loadingStateManager.updateProgress(0.8, 'Should not update');
      
      expect(loadingStateManager.currentState.progress, initialProgress);
      expect(loadingStateManager.currentState.hasError, true);
    });

    test('should not update phase when in error state', () {
      const errorMessage = 'Test error';
      loadingStateManager.reportError(errorMessage);
      
      final initialPhase = loadingStateManager.currentState.phase;
      loadingStateManager.updatePhase(LoadingPhase.ready);
      
      expect(loadingStateManager.currentState.phase, initialPhase);
      expect(loadingStateManager.currentState.hasError, true);
    });

    test('should reset state correctly', () {
      // First, put it in an error state
      loadingStateManager.reportError('Test error');
      expect(loadingStateManager.hasError, true);
      
      // Reset and verify
      loadingStateManager.reset();
      expect(loadingStateManager.currentState.phase, LoadingPhase.initializing);
      expect(loadingStateManager.hasError, false);
      expect(loadingStateManager.shouldShowLoadingScreen, true);
    });

    test('should notify listeners when state changes', () {
      bool notified = false;
      loadingStateManager.addListener(() {
        notified = true;
      });
      
      loadingStateManager.updateProgress(0.5, 'Test');
      expect(notified, true);
    });

    test('should complete initialization correctly', () {
      // Simulate completion
      loadingStateManager.updatePhase(LoadingPhase.ready);
      
      expect(loadingStateManager.isInitializationComplete, true);
      expect(loadingStateManager.shouldShowLoadingScreen, false);
    });
  });

  group('LoadingState', () {
    test('should create state for phase correctly', () {
      final state = LoadingState.forPhase(LoadingPhase.connectingFirebase);
      
      expect(state.phase, LoadingPhase.connectingFirebase);
      expect(state.statusMessage, LoadingPhase.connectingFirebase.displayText);
      expect(state.hasError, false);
      expect(state.progress, greaterThan(0.0));
    });

    test('should create error state correctly', () {
      const errorMessage = 'Test error';
      final state = LoadingState.error(errorMessage);
      
      expect(state.hasError, true);
      expect(state.errorMessage, errorMessage);
      expect(state.statusMessage, 'Error occurred');
    });

    test('should create completed state correctly', () {
      final state = LoadingState.completed();
      
      expect(state.phase, LoadingPhase.ready);
      expect(state.progress, 1.0);
      expect(state.isComplete, true);
      expect(state.hasError, false);
    });

    test('should calculate progress percentage correctly', () {
      final state = LoadingState(
        phase: LoadingPhase.initializing,
        progress: 0.75,
        statusMessage: 'Test',
      );
      
      expect(state.progressPercentage, 75);
    });

    test('should generate progress bar string correctly', () {
      final state = LoadingState(
        phase: LoadingPhase.initializing,
        progress: 0.5,
        statusMessage: 'Test',
      );
      
      final progressBar = state.progressBarString;
      expect(progressBar, contains('['));
      expect(progressBar, contains(']'));
      expect(progressBar, contains('50%'));
    });

    test('should determine completion status correctly', () {
      final completedState = LoadingState.completed();
      expect(completedState.isComplete, true);
      expect(completedState.shouldContinueLoading, false);
      
      final loadingState = LoadingState.forPhase(LoadingPhase.initializing);
      expect(loadingState.isComplete, false);
      expect(loadingState.shouldContinueLoading, true);
      
      final errorState = LoadingState.error('Test error');
      expect(errorState.isComplete, false);
      expect(errorState.shouldContinueLoading, false);
    });

    test('should copy with new values correctly', () {
      final originalState = LoadingState.forPhase(LoadingPhase.initializing);
      final newState = originalState.copyWith(
        progress: 0.8,
        statusMessage: 'Updated message',
      );
      
      expect(newState.phase, originalState.phase);
      expect(newState.progress, 0.8);
      expect(newState.statusMessage, 'Updated message');
    });
  });

  group('LoadingPhase', () {
    test('should have correct display text', () {
      expect(LoadingPhase.initializing.displayText, 'Initializing...');
      expect(LoadingPhase.connectingFirebase.displayText, 'Connecting to Firebase...');
      expect(LoadingPhase.loadingTopics.displayText, 'Loading topics...');
      expect(LoadingPhase.syncingData.displayText, 'Syncing data...');
      expect(LoadingPhase.ready.displayText, 'Ready');
    });

    test('should have all phases defined', () {
      expect(LoadingPhase.values.length, 5);
      expect(LoadingPhase.values, contains(LoadingPhase.initializing));
      expect(LoadingPhase.values, contains(LoadingPhase.connectingFirebase));
      expect(LoadingPhase.values, contains(LoadingPhase.loadingTopics));
      expect(LoadingPhase.values, contains(LoadingPhase.syncingData));
      expect(LoadingPhase.values, contains(LoadingPhase.ready));
    });
  });
}