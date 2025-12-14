import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import '../services/error_service.dart';
import '../constants/app_constants.dart';
import '../components/logo_widget.dart';
import '../theme/terminal_theme.dart';
import '../services/loading_state_manager.dart';
import '../services/first_run_manager.dart';
import '../state/app_state.dart';
import 'home_screen.dart';
import 'connect_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late LoadingStateManager _loadingStateManager;
  late FirstRunManager _firstRunManager;
  bool _isFirstRun = true;

  @override
  void initState() {
    super.initState();
    _loadingStateManager = LoadingStateManager();
    _firstRunManager = FirstRunManager();
    _setupLoadingListener();
    _startInitialization();
  }

  void _setupLoadingListener() {
    _loadingStateManager.addListener(() {
      if (mounted) {
        setState(() {
          // State updates will trigger rebuild with new loading state
        });
        
        // Check if loading is complete or has error
        if (_loadingStateManager.isInitializationComplete) {
          _navigateBasedOnConfig();
        } else if (_loadingStateManager.hasError) {
          _handleLoadingError();
        }
      }
    });
  }

  void _startInitialization() async {
    // Check if app is already initialized (e.g., from recent apps)
    final appState = Provider.of<AppState>(context, listen: false);
    if (appState.isInitialized) {
      // App already initialized, skip splash and go directly to appropriate screen
      final hasConfig = await _loadingStateManager.hasValidConfiguration();
      if (mounted) {
        if (hasConfig) {
          _navigateToHome();
        } else {
          _navigateToConnect();
        }
      }
      return;
    }
    
    // Small delay to show the splash screen briefly
    await Future.delayed(const Duration(milliseconds: 300));
    
    if (!mounted) return;
    
    // Check if this is first run
    _isFirstRun = await _firstRunManager.isFirstRun();
    
    if (_isFirstRun) {
      // For first-time users, skip complex initialization and go directly to connect
      await Future.delayed(const Duration(milliseconds: 500)); // Brief loading for UX
      if (mounted) {
        _navigateToConnect();
      }
    } else {
      // For returning users, do full initialization
      final success = await _loadingStateManager.initializeApp();
      
      if (!mounted) return;
      
      if (!success) {
        _handleLoadingError();
      }
    }
  }

  void _navigateBasedOnConfig() async {
    // For returning users, check if they have Firebase config
    final hasConfig = await _loadingStateManager.hasValidConfiguration();
    
    if (hasConfig) {
      _navigateToHome();
    } else {
      _navigateToConnect();
    }
  }

  void _navigateToHome() {
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const HomeScreen()),
        );
      }
    });
  }

  void _navigateToConnect() {
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const ConnectScreen()),
        );
      }
    });
  }

  void _handleLoadingError() {
    // Wait a moment to show the error, then navigate to connect screen
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        _navigateToConnect();
      }
    });
  }

  void _onLogoError() {
    ErrorService().logError(
      ErrorType.unknown,
      'Logo failed to load on splash screen',
    );
  }

  @override
  void dispose() {
    _loadingStateManager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loadingState = _loadingStateManager.currentState;
    
    return Scaffold(
      backgroundColor: TerminalColors.background,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Enhanced logo with dynamic loading states
              SplashLogoWidget(
                size: 180,
                showPulseAnimation: !loadingState.hasError,
                onError: _onLogoError,
              ),
              const SizedBox(height: AppConstants.largePadding * 2),
              
              // Dynamic status text based on loading state
              Text(
                _isFirstRun 
                    ? 'Welcome to Ting'
                    : (loadingState.hasError 
                        ? loadingState.errorMessage ?? 'An error occurred'
                        : loadingState.statusMessage),
                style: TextStyle(
                  color: _isFirstRun 
                      ? TerminalColors.purple
                      : (loadingState.hasError 
                          ? Colors.red 
                          : TerminalColors.purple),
                  fontSize: 16,
                  fontFamily: 'Courier New',
                  letterSpacing: 1.2,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppConstants.largePadding),
              
              // Simple loading indicator for first-time users
              if (_isFirstRun) ...[
                const SizedBox(height: AppConstants.defaultPadding),
                SizedBox(
                  width: 200,
                  height: 4,
                  child: LinearProgressIndicator(
                    backgroundColor: TerminalColors.text.withValues(alpha: 0.2),
                    valueColor: AlwaysStoppedAnimation<Color>(TerminalColors.purple),
                  ),
                ),
                const SizedBox(height: AppConstants.smallPadding),
                Text(
                  'Setting up your terminal...',
                  style: TextStyle(
                    color: TerminalColors.text.withValues(alpha: 0.8),
                    fontSize: 12,
                    fontFamily: 'Courier New',
                  ),
                ),
              ] else if (!loadingState.hasError) ...[
                // Complex loading states for returning users only
                Text(
                  loadingState.phase.displayText,
                  style: TextStyle(
                    color: TerminalColors.text.withValues(alpha: 0.8),
                    fontSize: 14,
                    fontFamily: 'Courier New',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppConstants.largePadding),
                
                // Progress indicator
                Container(
                  width: 200,
                  height: 4,
                  decoration: BoxDecoration(
                    color: TerminalColors.text.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: loadingState.progress,
                    child: Container(
                      decoration: BoxDecoration(
                        color: TerminalColors.purple,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ] else ...[
                // Error state
                const SizedBox(height: AppConstants.defaultPadding),
                const Icon(
                  Icons.error_outline,
                  color: Colors.red,
                  size: 48,
                ),
                const SizedBox(height: AppConstants.defaultPadding),
                Text(
                  "Initialization failed",
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppConstants.smallPadding),
                Text(
                  "Redirecting to setup...",
                  style: TextStyle(
                    color: TerminalColors.text.withValues(alpha: 0.7),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: AppConstants.defaultPadding),
                
                // Retry button for errors
                ElevatedButton(
                  onPressed: () {
                    _loadingStateManager.reset();
                    _startInitialization();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TerminalColors.purple,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                  child: const Text('Retry'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
