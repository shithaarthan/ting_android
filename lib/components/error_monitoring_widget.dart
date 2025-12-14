import 'package:flutter/material.dart';
import '../services/error_service.dart';
import '../services/error_monitoring_service.dart';
import '../services/error_dialog_service.dart';
import '../theme/terminal_theme.dart';

/// Widget for displaying error monitoring information and health status
class ErrorMonitoringWidget extends StatefulWidget {
  final bool showHealthScore;
  final bool showErrorCount;
  final bool showRecentErrors;
  final VoidCallback? onTap;

  const ErrorMonitoringWidget({
    super.key,
    this.showHealthScore = true,
    this.showErrorCount = true,
    this.showRecentErrors = false,
    this.onTap,
  });

  @override
  State<ErrorMonitoringWidget> createState() => _ErrorMonitoringWidgetState();
}

class _ErrorMonitoringWidgetState extends State<ErrorMonitoringWidget> {
  final ErrorService _errorService = ErrorService();
  final ErrorMonitoringService _monitoringService = ErrorMonitoringService();
  final ErrorDialogService _dialogService = ErrorDialogService();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<ErrorMetrics>(
      stream: _monitoringService.metricsStream,
      initialData: _monitoringService.currentMetrics,
      builder: (context, snapshot) {
        final metrics = snapshot.data ?? ErrorMetrics.empty();
        
        return GestureDetector(
          onTap: widget.onTap ?? () => _showErrorDetails(context, metrics),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: TerminalColors.background.withOpacity(0.8),
              border: Border.all(
                color: _getHealthColor(metrics.healthScore),
                width: 1,
              ),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _getHealthIcon(metrics.healthScore),
                  color: _getHealthColor(metrics.healthScore),
                  size: 16,
                ),
                const SizedBox(width: 6),
                if (widget.showHealthScore) ...[
                  Text(
                    '${metrics.healthScore.toInt()}%',
                    style: TextStyle(
                      color: _getHealthColor(metrics.healthScore),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                if (widget.showErrorCount) ...[
                  Text(
                    '${metrics.errors1h}',
                    style: const TextStyle(
                      color: TerminalColors.text,
                      fontSize: 12,
                    ),
                  ),
                  const Text(
                    ' errors/hr',
                    style: TextStyle(
                      color: TerminalColors.text,
                      fontSize: 10,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  void _showErrorDetails(BuildContext context, ErrorMetrics metrics) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _ErrorDetailsBottomSheet(
        metrics: metrics,
        errorService: _errorService,
        dialogService: _dialogService,
      ),
    );
  }

  Color _getHealthColor(double healthScore) {
    if (healthScore >= 90) return Colors.green;
    if (healthScore >= 70) return Colors.orange;
    if (healthScore >= 50) return Colors.red;
    return Colors.red.shade900;
  }

  IconData _getHealthIcon(double healthScore) {
    if (healthScore >= 90) return Icons.check_circle;
    if (healthScore >= 70) return Icons.warning;
    if (healthScore >= 50) return Icons.error;
    return Icons.dangerous;
  }
}

/// Bottom sheet for displaying detailed error information
class _ErrorDetailsBottomSheet extends StatelessWidget {
  final ErrorMetrics metrics;
  final ErrorService errorService;
  final ErrorDialogService dialogService;

  const _ErrorDetailsBottomSheet({
    required this.metrics,
    required this.errorService,
    required this.dialogService,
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
                        Icons.monitor_heart,
                        color: TerminalColors.purple,
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'System Health',
                        style: TextStyle(
                          color: TerminalColors.text,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildHealthScoreCard(),
                  const SizedBox(height: 16),
                  _buildErrorSummary(),
                  const SizedBox(height: 16),
                  _buildRecentErrors(),
                  const SizedBox(height: 16),
                  _buildActionButtons(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHealthScoreCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TerminalColors.background.withOpacity(0.5),
        border: Border.all(color: TerminalColors.purple.withOpacity(0.3)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Health Score',
                  style: TextStyle(
                    color: TerminalColors.purple,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${metrics.healthScore.toInt()}%',
                  style: TextStyle(
                    color: _getHealthColor(metrics.healthScore),
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Errors (24h)',
                  style: TextStyle(
                    color: TerminalColors.purple,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${metrics.errors24h}',
                  style: const TextStyle(
                    color: TerminalColors.text,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Critical',
                  style: TextStyle(
                    color: TerminalColors.purple,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${metrics.criticalErrorCount}',
                  style: TextStyle(
                    color: metrics.criticalErrorCount > 0 ? Colors.red : TerminalColors.text,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorSummary() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Error Summary',
          style: TextStyle(
            color: TerminalColors.purple,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildErrorStat('Last Hour', '${metrics.errors1h}'),
            ),
            Expanded(
              child: _buildErrorStat('Last 15min', '${metrics.errors15m}'),
            ),
            Expanded(
              child: _buildErrorStat('Rate/hr', '${metrics.errorRate1h.toStringAsFixed(1)}'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildErrorStat(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: TerminalColors.text,
            fontSize: 10,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: TerminalColors.text,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildRecentErrors() {
    final recentErrors = errorService.recentErrors.take(5).toList();
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Recent Errors',
          style: TextStyle(
            color: TerminalColors.purple,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        if (recentErrors.isEmpty)
          const Text(
            'No recent errors',
            style: TextStyle(
              color: TerminalColors.text,
              fontSize: 12,
            ),
          )
        else
          ...recentErrors.map((error) => _buildErrorItem(error)),
      ],
    );
  }

  Widget _buildErrorItem(AppError error) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: TerminalColors.background.withOpacity(0.3),
        border: Border.all(color: _getSeverityColor(error.severity).withOpacity(0.5)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          Icon(
            _getSeverityIcon(error.severity),
            color: _getSeverityColor(error.severity),
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${error.type.name} - ${error.component ?? 'unknown'}',
                  style: const TextStyle(
                    color: TerminalColors.text,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  error.message,
                  style: const TextStyle(
                    color: TerminalColors.text,
                    fontSize: 9,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Text(
            _formatTime(error.timestamp),
            style: const TextStyle(
              color: TerminalColors.text,
              fontSize: 8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: TerminalColors.purple,
              foregroundColor: Colors.white,
            ),
            child: const Text('Close'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ElevatedButton(
            onPressed: () {
              errorService.clearErrors();
              Navigator.of(context).pop();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Clear Errors'),
          ),
        ),
      ],
    );
  }

  Color _getHealthColor(double healthScore) {
    if (healthScore >= 90) return Colors.green;
    if (healthScore >= 70) return Colors.orange;
    if (healthScore >= 50) return Colors.red;
    return Colors.red.shade900;
  }

  Color _getSeverityColor(ErrorSeverity severity) {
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

  IconData _getSeverityIcon(ErrorSeverity severity) {
    switch (severity) {
      case ErrorSeverity.low:
        return Icons.warning;
      case ErrorSeverity.medium:
        return Icons.error;
      case ErrorSeverity.high:
        return Icons.dangerous;
      case ErrorSeverity.critical:
        return Icons.crisis_alert;
    }
  }

  String _formatTime(DateTime timestamp) {
    final now = DateTime.now();
    final diff = now.difference(timestamp);
    
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    return '${diff.inDays}d';
  }
}