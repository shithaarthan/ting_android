import 'package:flutter/material.dart';
import 'error_service.dart';
import 'error_recovery_service.dart';
import '../theme/terminal_theme.dart';

/// Service for displaying user-friendly error dialogs and recovery options
class ErrorDialogService {
  static final ErrorDialogService _instance = ErrorDialogService._internal();
  factory ErrorDialogService() => _instance;
  ErrorDialogService._internal();

  final ErrorService _errorService = ErrorService();
  final ErrorRecoveryService _recoveryService = ErrorRecoveryService();

  /// Show error dialog with recovery options
  Future<void> showErrorDialog(
    BuildContext context,
    AppError error, {
    bool showTechnicalDetails = false,
    VoidCallback? onDismiss,
  }) async {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return _ErrorDialog(
          error: error,
          showTechnicalDetails: showTechnicalDetails,
          onDismiss: onDismiss,
          recoveryService: _recoveryService,
        );
      },
    );
  }

  /// Show simple error snackbar for non-critical errors
  void showErrorSnackBar(
    BuildContext context,
    AppError error, {
    Duration duration = const Duration(seconds: 4),
  }) {
    final messenger = ScaffoldMessenger.of(context);
    
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              _getErrorIcon(error.type),
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                error.userFriendlyMessage,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
        backgroundColor: _getErrorColor(error.severity),
        duration: duration,
        action: error.suggestedActions.isNotEmpty
            ? SnackBarAction(
                label: 'Fix',
                textColor: Colors.white,
                onPressed: () => _handleQuickRecovery(context, error),
              )
            : null,
      ),
    );
  }

  /// Show error bottom sheet with detailed information
  Future<void> showErrorBottomSheet(
    BuildContext context,
    AppError error,
  ) async {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return _ErrorBottomSheet(
          error: error,
          recoveryService: _recoveryService,
        );
      },
    );
  }

  /// Handle quick recovery from snackbar
  void _handleQuickRecovery(BuildContext context, AppError error) {
    if (error.suggestedActions.isNotEmpty) {
      final action = error.suggestedActions.first;
      _recoveryService.performManualRecovery(action, component: error.component);
    }
  }

  /// Get icon for error type
  IconData _getErrorIcon(ErrorType type) {
    switch (type) {
      case ErrorType.network:
        return Icons.wifi_off;
      case ErrorType.firebase:
        return Icons.cloud_off;
      case ErrorType.database:
        return Icons.storage;
      case ErrorType.permission:
        return Icons.security;
      case ErrorType.storage:
        return Icons.folder_off;
      case ErrorType.validation:
        return Icons.warning;
      case ErrorType.loading:
        return Icons.refresh;
      case ErrorType.notification:
        return Icons.notifications_off;
      case ErrorType.persistence:
        return Icons.save_alt;
      case ErrorType.unreadCount:
        return Icons.badge;
      case ErrorType.unknown:
        return Icons.error;
    }
  }

  /// Get color for error severity
  Color _getErrorColor(ErrorSeverity severity) {
    switch (severity) {
      case ErrorSeverity.low:
        return Colors.orange;
      case ErrorSeverity.medium:
        return Colors.red;
      case ErrorSeverity.high:
        return Colors.red.shade700;
      case ErrorSeverity.critical:
        return Colors.red.shade900;
    }
  }
}

/// Error dialog widget
class _ErrorDialog extends StatefulWidget {
  final AppError error;
  final bool showTechnicalDetails;
  final VoidCallback? onDismiss;
  final ErrorRecoveryService recoveryService;

  const _ErrorDialog({
    required this.error,
    required this.showTechnicalDetails,
    this.onDismiss,
    required this.recoveryService,
  });

  @override
  State<_ErrorDialog> createState() => _ErrorDialogState();
}

class _ErrorDialogState extends State<_ErrorDialog> {
  bool _showDetails = false;
  bool _isRecovering = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: TerminalColors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: TerminalColors.purple, width: 1),
      ),
      title: Row(
        children: [
          Icon(
            _getErrorIcon(),
            color: _getErrorColor(),
            size: 24,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _getErrorTitle(),
              style: const TextStyle(
                color: TerminalColors.text,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.error.userFriendlyMessage,
              style: const TextStyle(
                color: TerminalColors.text,
                fontSize: 14,
              ),
            ),
            if (widget.error.recoveryInstructions != null) ...[
              const SizedBox(height: 12),
              Text(
                'Recovery Instructions:',
                style: TextStyle(
                  color: TerminalColors.purple,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.error.recoveryInstructions!,
                style: const TextStyle(
                  color: TerminalColors.text,
                  fontSize: 12,
                ),
              ),
            ],
            if (widget.showTechnicalDetails || _showDetails) ...[
              const SizedBox(height: 16),
              ExpansionTile(
                title: const Text(
                  'Technical Details',
                  style: TextStyle(
                    color: TerminalColors.purple,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                initiallyExpanded: _showDetails,
                onExpansionChanged: (expanded) {
                  setState(() {
                    _showDetails = expanded;
                  });
                },
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: TerminalColors.background.withOpacity(0.5),
                      border: Border.all(color: TerminalColors.purple.withOpacity(0.3)),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      widget.error.technicalDetails,
                      style: const TextStyle(
                        color: TerminalColors.text,
                        fontSize: 10,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (!widget.showTechnicalDetails && !_showDetails)
          TextButton(
            onPressed: () {
              setState(() {
                _showDetails = true;
              });
            },
            child: const Text(
              'Details',
              style: TextStyle(color: TerminalColors.purple),
            ),
          ),
        ...widget.error.suggestedActions.map((action) => _buildActionButton(action)),
        TextButton(
          onPressed: _isRecovering ? null : () {
            Navigator.of(context).pop();
            widget.onDismiss?.call();
          },
          child: Text(
            'Close',
            style: TextStyle(
              color: _isRecovering ? TerminalColors.text.withOpacity(0.5) : TerminalColors.text,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton(RecoveryAction action) {
    return ElevatedButton(
      onPressed: _isRecovering ? null : () => _performRecovery(action),
      style: ElevatedButton.styleFrom(
        backgroundColor: TerminalColors.purple,
        foregroundColor: Colors.white,
        disabledBackgroundColor: TerminalColors.purple.withOpacity(0.5),
      ),
      child: _isRecovering
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          : Text(_getActionLabel(action)),
    );
  }

  Future<void> _performRecovery(RecoveryAction action) async {
    setState(() {
      _isRecovering = true;
    });

    try {
      final success = await widget.recoveryService.performManualRecovery(
        action,
        component: widget.error.component,
      );

      if (success) {
        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Recovery completed successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Recovery failed. Please try again.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Recovery error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isRecovering = false;
        });
      }
    }
  }

  IconData _getErrorIcon() {
    switch (widget.error.type) {
      case ErrorType.network:
        return Icons.wifi_off;
      case ErrorType.firebase:
        return Icons.cloud_off;
      case ErrorType.database:
        return Icons.storage;
      case ErrorType.permission:
        return Icons.security;
      case ErrorType.storage:
        return Icons.folder_off;
      case ErrorType.validation:
        return Icons.warning;
      case ErrorType.loading:
        return Icons.refresh;
      case ErrorType.notification:
        return Icons.notifications_off;
      case ErrorType.persistence:
        return Icons.save_alt;
      case ErrorType.unreadCount:
        return Icons.badge;
      case ErrorType.unknown:
        return Icons.error;
    }
  }

  Color _getErrorColor() {
    switch (widget.error.severity) {
      case ErrorSeverity.low:
        return Colors.orange;
      case ErrorSeverity.medium:
        return Colors.red;
      case ErrorSeverity.high:
        return Colors.red.shade700;
      case ErrorSeverity.critical:
        return Colors.red.shade900;
    }
  }

  String _getErrorTitle() {
    switch (widget.error.severity) {
      case ErrorSeverity.low:
        return 'Warning';
      case ErrorSeverity.medium:
        return 'Error';
      case ErrorSeverity.high:
        return 'Critical Error';
      case ErrorSeverity.critical:
        return 'System Error';
    }
  }

  String _getActionLabel(RecoveryAction action) {
    switch (action) {
      case RecoveryAction.retry:
        return 'Retry';
      case RecoveryAction.refresh:
        return 'Refresh';
      case RecoveryAction.restart:
        return 'Restart';
      case RecoveryAction.reconfigure:
        return 'Reconfigure';
      case RecoveryAction.ignore:
        return 'Ignore';
      case RecoveryAction.manual:
        return 'Fix Manually';
    }
  }
}

/// Error bottom sheet widget
class _ErrorBottomSheet extends StatelessWidget {
  final AppError error;
  final ErrorRecoveryService recoveryService;

  const _ErrorBottomSheet({
    required this.error,
    required this.recoveryService,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: TerminalColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        border: Border(
          top: BorderSide(color: TerminalColors.purple, width: 2),
          left: BorderSide(color: TerminalColors.purple, width: 1),
          right: BorderSide(color: TerminalColors.purple, width: 1),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: TerminalColors.purple,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        _getErrorIcon(error.type),
                        color: _getErrorColor(error.severity),
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          error.userFriendlyMessage,
                          style: const TextStyle(
                            color: TerminalColors.text,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (error.recoveryInstructions != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      error.recoveryInstructions!,
                      style: const TextStyle(
                        color: TerminalColors.text,
                        fontSize: 14,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: error.suggestedActions.map((action) {
                      return ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          recoveryService.performManualRecovery(
                            action,
                            component: error.component,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TerminalColors.purple,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(_getActionLabel(action)),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getErrorIcon(ErrorType type) {
    switch (type) {
      case ErrorType.network:
        return Icons.wifi_off;
      case ErrorType.firebase:
        return Icons.cloud_off;
      case ErrorType.database:
        return Icons.storage;
      case ErrorType.permission:
        return Icons.security;
      case ErrorType.storage:
        return Icons.folder_off;
      case ErrorType.validation:
        return Icons.warning;
      case ErrorType.loading:
        return Icons.refresh;
      case ErrorType.notification:
        return Icons.notifications_off;
      case ErrorType.persistence:
        return Icons.save_alt;
      case ErrorType.unreadCount:
        return Icons.badge;
      case ErrorType.unknown:
        return Icons.error;
    }
  }

  Color _getErrorColor(ErrorSeverity severity) {
    switch (severity) {
      case ErrorSeverity.low:
        return Colors.orange;
      case ErrorSeverity.medium:
        return Colors.red;
      case ErrorSeverity.high:
        return Colors.red.shade700;
      case ErrorSeverity.critical:
        return Colors.red.shade900;
    }
  }

  String _getActionLabel(RecoveryAction action) {
    switch (action) {
      case RecoveryAction.retry:
        return 'Retry';
      case RecoveryAction.refresh:
        return 'Refresh';
      case RecoveryAction.restart:
        return 'Restart';
      case RecoveryAction.reconfigure:
        return 'Reconfigure';
      case RecoveryAction.ignore:
        return 'Ignore';
      case RecoveryAction.manual:
        return 'Fix Manually';
    }
  }
}