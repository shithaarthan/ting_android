import 'package:flutter/material.dart';
import '../theme/terminal_theme.dart';
import '../constants/app_constants.dart';
import '../services/error_service.dart';

/// A reusable widget for displaying the app logo with consistent sizing and error handling.
/// 
/// Features:
/// - Consistent logo sizing and positioning across the app
/// - Graceful fallback to terminal icon when logo is unavailable
/// - Error handling and reporting for logo loading failures
/// - Responsive sizing for different screen contexts
class LogoWidget extends StatefulWidget {
  /// The size of the logo. Defaults to 120.0
  final double size;
  
  /// Whether to show the fallback icon when logo fails to load
  final bool showFallback;
  
  /// Callback function called when logo loading fails
  final VoidCallback? onError;
  
  /// Whether to show a loading indicator while the logo loads
  final bool showLoadingIndicator;
  
  /// Custom fallback icon to use instead of the default terminal icon
  final IconData? customFallbackIcon;
  
  /// Color for the fallback icon. Defaults to TerminalColors.purple
  final Color? fallbackIconColor;

  const LogoWidget({
    super.key,
    this.size = 120.0,
    this.showFallback = true,
    this.onError,
    this.showLoadingIndicator = true,
    this.customFallbackIcon,
    this.fallbackIconColor,
  });

  @override
  State<LogoWidget> createState() => _LogoWidgetState();
}

class _LogoWidgetState extends State<LogoWidget> {
  bool _hasError = false;
  bool _isLoading = true;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: _hasError ? _buildFallbackWidget() : _buildLogoWidget(),
    );
  }

  Widget _buildLogoWidget() {
    return Image.asset(
      'assets/logo.png',
      width: widget.size,
      height: widget.size,
      fit: BoxFit.contain,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) {
          _isLoading = false;
          return child;
        }
        
        if (frame == null) {
          // Still loading
          return widget.showLoadingIndicator 
              ? _buildLoadingWidget() 
              : const SizedBox.shrink();
        } else {
          // Loaded successfully
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _isLoading) {
              setState(() {
                _isLoading = false;
              });
            }
          });
          return child;
        }
      },
      errorBuilder: (context, error, stackTrace) {
        // Log the error for debugging
        ErrorService().logError(
          ErrorType.unknown,
          'Logo loading failed: $error',
          originalError: error,
          stackTrace: stackTrace,
        );
        
        // Update state to show fallback
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_hasError) {
            setState(() {
              _hasError = true;
              _isLoading = false;
            });
            
            // Call error callback if provided
            widget.onError?.call();
          }
        });
        
        return widget.showFallback 
            ? _buildFallbackWidget() 
            : const SizedBox.shrink();
      },
    );
  }

  Widget _buildFallbackWidget() {
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        border: Border.all(
          color: (widget.fallbackIconColor ?? TerminalColors.purple).withValues(alpha: 0.3),
          width: 2,
        ),
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
      ),
      child: Icon(
        widget.customFallbackIcon ?? Icons.terminal,
        size: widget.size * 0.6, // Make icon 60% of container size
        color: widget.fallbackIconColor ?? TerminalColors.purple,
      ),
    );
  }

  Widget _buildLoadingWidget() {
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        border: Border.all(
          color: TerminalColors.purple.withValues(alpha: 0.3),
          width: 2,
        ),
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
      ),
      child: Center(
        child: SizedBox(
          width: widget.size * 0.3,
          height: widget.size * 0.3,
          child: const CircularProgressIndicator(
            color: TerminalColors.purple,
            strokeWidth: 2,
          ),
        ),
      ),
    );
  }
}

/// A specialized version of LogoWidget for splash screens with enhanced loading states
class SplashLogoWidget extends StatelessWidget {
  /// The size of the logo. Defaults to 150.0 for splash screens
  final double size;
  
  /// Whether to show pulsing animation
  final bool showPulseAnimation;
  
  /// Callback function called when logo loading fails
  final VoidCallback? onError;

  const SplashLogoWidget({
    super.key,
    this.size = 150.0,
    this.showPulseAnimation = true,
    this.onError,
  });

  @override
  Widget build(BuildContext context) {
    Widget logo = LogoWidget(
      size: size,
      showFallback: true,
      onError: onError,
      showLoadingIndicator: true,
    );

    if (showPulseAnimation) {
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.8, end: 1.0),
        duration: const Duration(milliseconds: 1500),
        builder: (context, value, child) {
          return Transform.scale(
            scale: value,
            child: Opacity(
              opacity: 0.7 + (value * 0.3), // Fade from 70% to 100% opacity
              child: child,
            ),
          );
        },
        child: logo,
      );
    }

    return logo;
  }
}

/// A compact version of LogoWidget for app bars and small spaces
class CompactLogoWidget extends StatelessWidget {
  /// The size of the compact logo. Defaults to 32.0
  final double size;
  
  /// Callback function called when logo loading fails
  final VoidCallback? onError;

  const CompactLogoWidget({
    super.key,
    this.size = 32.0,
    this.onError,
  });

  @override
  Widget build(BuildContext context) {
    return LogoWidget(
      size: size,
      showFallback: true,
      onError: onError,
      showLoadingIndicator: false, // No loading indicator for compact version
      customFallbackIcon: Icons.terminal_outlined, // Use outlined version for smaller sizes
    );
  }
}