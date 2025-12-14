/// Loading phases that the app goes through during initialization
enum LoadingPhase {
  initializing('Initializing...'),
  connectingFirebase('Connecting to Firebase...'),
  loadingTopics('Loading topics...'),
  syncingData('Syncing data...'),
  ready('Ready');

  const LoadingPhase(this.displayText);
  final String displayText;
}

/// Represents the current loading state of the application
class LoadingState {
  final LoadingPhase phase;
  final double progress;
  final String statusMessage;
  final bool hasError;
  final String? errorMessage;

  const LoadingState({
    required this.phase,
    required this.progress,
    required this.statusMessage,
    this.hasError = false,
    this.errorMessage,
  });

  /// Creates a loading state for a specific phase with calculated progress
  factory LoadingState.forPhase(LoadingPhase phase, {String? customMessage}) {
    final phaseProgress = _getProgressForPhase(phase);
    return LoadingState(
      phase: phase,
      progress: phaseProgress,
      statusMessage: customMessage ?? phase.displayText,
    );
  }

  /// Creates an error state
  factory LoadingState.error(String errorMessage, {LoadingPhase? phase}) {
    return LoadingState(
      phase: phase ?? LoadingPhase.initializing,
      progress: 0.0,
      statusMessage: 'Error occurred',
      hasError: true,
      errorMessage: errorMessage,
    );
  }

  /// Creates a completed loading state
  factory LoadingState.completed() {
    return const LoadingState(
      phase: LoadingPhase.ready,
      progress: 1.0,
      statusMessage: 'Ready',
    );
  }

  /// Calculate progress percentage (0-100) for display
  int get progressPercentage => (progress * 100).round();

  /// Generate progress bar string for terminal-style display
  String get progressBarString {
    const int totalBars = 20;
    int filledBars = (progress * totalBars).round();
    String barString = "|" * filledBars;
    String spaceString = "." * (totalBars - filledBars);
    return "[$barString$spaceString] $progressPercentage%";
  }

  /// Check if loading is complete
  bool get isComplete => phase == LoadingPhase.ready && !hasError;

  /// Check if loading should continue
  bool get shouldContinueLoading => !hasError && !isComplete;

  LoadingState copyWith({
    LoadingPhase? phase,
    double? progress,
    String? statusMessage,
    bool? hasError,
    String? errorMessage,
  }) {
    return LoadingState(
      phase: phase ?? this.phase,
      progress: progress ?? this.progress,
      statusMessage: statusMessage ?? this.statusMessage,
      hasError: hasError ?? this.hasError,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  String toString() {
    return 'LoadingState(phase: $phase, progress: $progress, statusMessage: $statusMessage, hasError: $hasError)';
  }

  /// Calculate progress value (0.0-1.0) for each loading phase
  static double _getProgressForPhase(LoadingPhase phase) {
    switch (phase) {
      case LoadingPhase.initializing:
        return 0.1;
      case LoadingPhase.connectingFirebase:
        return 0.3;
      case LoadingPhase.loadingTopics:
        return 0.6;
      case LoadingPhase.syncingData:
        return 0.9;
      case LoadingPhase.ready:
        return 1.0;
    }
  }
}