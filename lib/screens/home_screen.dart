import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'dart:async';
import '../state/app_state.dart';
import '../services/firebase_service.dart';
import '../services/error_service.dart';
import '../theme/terminal_theme.dart';
import '../constants/app_constants.dart';
import '../components/terminal_ui.dart';
import 'log_screen.dart';
import 'connect_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final TextEditingController _topicController = TextEditingController();
  StreamSubscription<RemoteMessage>? _messageSubscription;

  @override
  void initState() {
    super.initState();
    // Add lifecycle observer to refresh counts when app resumes
    WidgetsBinding.instance.addObserver(this);
    // Initialize AppState to load topics from storage BEFORE showing UI
    _initializeAppState();
    // Setup Firebase message listener with proper error handling
    _setupMessageListener();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Refresh unread counts when app comes back to foreground
    if (state == AppLifecycleState.resumed) {
      _refreshOnResume();
    }
  }

  Future<void> _refreshOnResume() async {
    if (!mounted) return;
    // Refresh unread counts when app resumes from background
    await context.read<AppState>().refreshUnreadCounts();
  }

  Future<void> _initializeAppState() async {
    final appState = context.read<AppState>();
    if (!appState.isInitialized) {
      await appState.initialize();
      // Force rebuild after topics are loaded to prevent flash
      if (mounted) {
        setState(() {});
      }
    }
  }

  void _setupMessageListener() {
    _messageSubscription?.cancel();
    _messageSubscription = FirebaseService().onMessage.listen(
      (RemoteMessage message) {
        if (!mounted) return;
        try {
          // Extract topic from message
          String? topic = _extractTopicFromMessage(message);
          if (topic != null && context.read<AppState>().topics.contains(topic)) {
            // Show notification snackbar
            _showMessageNotification(message);
            // Refresh unread counts
            context.read<AppState>().refreshUnreadCounts();
          }
        } catch (e, stackTrace) {
          ErrorService().logError(
            ErrorType.firebase,
            'Failed to process incoming message: $e',
            originalError: e,
            stackTrace: stackTrace,
          );
        }
      },
      onError: (error) {
        ErrorService().logFirebaseError(error, context: 'HomeScreen message listener');
      },
    );
  }

  String? _extractTopicFromMessage(RemoteMessage message) {
    if (message.from != null && message.from!.startsWith("/topics/")) {
      return message.from!.replaceFirst("/topics/", "");
    }
    return null;
  }

  void _showMessageNotification(RemoteMessage message) {
    // Only show snackbar notification, not system notification
    // System notifications are handled by NotificationManager for background messages
    String? title = message.notification?.title;
    String? body = message.notification?.body;

    // Fallback for Data Messages
    if (title == null && message.data.isNotEmpty) {
      title = message.data['title'] ?? AppConstants.appName;
      body = message.data['body'] ?? 'New message received';
    }

    if (title != null && body != null) {
      TerminalSnackBar.showWithAction(
        context: context,
        message: "[NEW MSG] $title: $body",
        actionLabel: 'VIEW',
        onActionPressed: () {
          final topic = _extractTopicFromMessage(message);
          if (topic != null) {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => LogScreen(topic: topic),
              ),
            ).then((_) {
              if (mounted) {
                // Refresh unread counts when returning from log screen
                context.read<AppState>().refreshUnreadCounts();
              }
            });
          }
        },
      );
    }
  }

  void showAddTopicDialog() {
    _topicController.clear();
    showDialog(
      context: context,
      builder: (context) => AddTopicDialog(
        controller: _topicController,
        onAddTopic: (topicName) async {
          await _handleAddTopic(topicName);
        },
      ),
    );
  }

  Future<void> _handleAddTopic(String topicName) async {
    final appState = context.read<AppState>();
    final previousTopics = List<String>.from(appState.topics);

    try {
      await appState.addTopic(topicName);
      // Wait a moment for state to update
      await Future.delayed(const Duration(milliseconds: 100));

      if (mounted) {
        // Check if topic was actually added successfully
        if (appState.topics.contains(topicName) &&
            !previousTopics.contains(topicName) &&
            appState.errorMessage == null) {
          Navigator.of(context).pop();
          _showSuccessDialog(topicName);
        } else if (appState.errorMessage != null) {
          Navigator.of(context).pop();
          _showErrorDialog(appState.errorMessage!, topicName);
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop();
        _showErrorDialog(e.toString(), topicName);
      }
    }
  }

  void _showSuccessDialog(String topicName) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: TerminalColors.background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.borderRadius),
            side: BorderSide(color: TerminalColors.purple, width: 1),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_circle,
                color: TerminalColors.purple,
                size: 48,
              ),
              SizedBox(height: AppConstants.defaultPadding),
              Text(
                'Topic Created Successfully!',
                style: TextStyle(
                  color: TerminalColors.purple,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: AppConstants.smallPadding),
              Text(
                'Topic "$topicName" has been added to your list.',
                style: TextStyle(
                  color: TerminalColors.text,
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
          actions: [
            TerminalButton(
              text: 'OK',
              onPressed: () {
                Navigator.of(context).pop();
              },
              width: 100,
            ),
          ],
        );
      },
    );
  }

  void _showErrorDialog(String errorMessage, String topicName) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: TerminalColors.background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.borderRadius),
            side: BorderSide(color: Colors.red, width: 1),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline,
                color: Colors.red,
                size: 48,
              ),
              SizedBox(height: AppConstants.defaultPadding),
              Text(
                'Failed to Create Topic',
                style: TextStyle(
                  color: Colors.red,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: AppConstants.smallPadding),
              Text(
                errorMessage,
                style: TextStyle(
                  color: TerminalColors.text,
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
          actions: [
            TerminalButton(
              text: 'OK',
              onPressed: () {
                Navigator.of(context).pop();
              },
              width: 100,
              backgroundColor: Colors.red,
            ),
          ],
        );
      },
    );
  }

  void _showDeleteTopicDialog(String topic) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: TerminalColors.background,
        title: const Text("Delete Topic?", style: TextStyle(color: Colors.red)),
        content: Text(
          "Are you sure you want to delete #$topic?",
          style: const TextStyle(color: TerminalColors.text),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text("CANCEL", style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text("DELETE", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    ).then((shouldDelete) async {
      if (shouldDelete == true) {
        await context.read<AppState>().deleteTopic(topic);
        if (mounted) {
          TerminalSnackBar.showSuccess(
            context,
            'Topic "$topic" deleted successfully',
          );
        }
      }
    });
  }

  void _disconnect() async {
    final shouldDisconnect = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: TerminalColors.background,
        title: const Text("Disconnect?", style: TextStyle(color: Colors.white)),
        content: const Text(
          "Are you sure you want to terminate the connection?",
          style: TextStyle(color: TerminalColors.text),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text("CANCEL", style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text("DISCONNECT", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (shouldDisconnect == true) {
      try {
        await context.read<AppState>().disconnectAll();
        if (mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const ConnectScreen()),
            (route) => false,
          );
          TerminalSnackBar.showSuccess(context, 'Disconnected successfully');
        }
      } catch (e, stackTrace) {
        ErrorService().logError(
          ErrorType.unknown,
          'Failed to disconnect: $e',
          originalError: e,
          stackTrace: stackTrace,
        );
        if (mounted) {
          TerminalSnackBar.showError(context, 'Failed to disconnect');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, appState, child) {
        // Show loading indicator while app is initializing to prevent flash of empty state
        if (!appState.isInitialized) {
          return Scaffold(
            backgroundColor: TerminalColors.background,
            appBar: TerminalAppBar(
              title: AppConstants.appName,
              leading: const SizedBox.shrink(),
            ),
            body: const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(TerminalColors.purple),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Loading topics...',
                    style: TextStyle(
                      color: TerminalColors.text,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        
        return PopScope(
          canPop: false,
          onPopInvoked: (didPop) async {
            if (didPop) return;
            // Check if Firebase is connected
            final hasConfig = await appState.storageService.hasConfig();
            if (hasConfig) {
              // If connected, exit the app
              if (mounted) {
                Navigator.of(context).pop();
                // Exit the app completely
                SystemNavigator.pop();
              }
            } else {
              // If not connected, allow back navigation to connect screen
              if (mounted) {
                Navigator.of(context).pop();
              }
            }
          },
          child: Scaffold(
            appBar: TerminalAppBar(
              title: AppConstants.appName,
              leading: const SizedBox.shrink(), // Remove back button on home screen
              actions: [
                IconButton(
                  icon: const Icon(Icons.power_settings_new, semanticLabel: 'Disconnect'),
                  onPressed: _disconnect,
                  tooltip: 'Disconnect from Firebase',
                ),
              ],
            ),
          body: Column(
            children: [
              if (appState.errorMessage != null) ...[
                Container(
                  width: double.infinity,
                  color: Colors.red.withValues(alpha: 0.1),
                  padding: const EdgeInsets.all(AppConstants.defaultPadding),
                  child: Row(
                    children: [
                      const Icon(Icons.error, color: Colors.red, size: 20),
                      const SizedBox(width: AppConstants.smallPadding),
                      Expanded(
                        child: Text(
                          appState.errorMessage!,
                          style: const TextStyle(color: Colors.red, fontSize: 14),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.red, size: 16),
                        onPressed: () => appState.clearError(),
                      ),
                    ],
                  ),
                ),
              ],
              Expanded(
                child: appState.topics.isEmpty
                    ? const EmptyState()
                    : TopicList(
                        topics: appState.topics,
                        unreadCounts: appState.unreadCounts,
                        onTopicTap: (topic) async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => LogScreen(topic: topic),
                            ),
                          );
                          if (mounted) {
                            // Refresh unread counts when returning from log screen
                            await appState.refreshUnreadCounts();
                          }
                        },
                        onTopicLongPress: _showDeleteTopicDialog,
                      ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: showAddTopicDialog,
            backgroundColor: TerminalColors.purple,
            child: const Icon(Icons.add, color: Colors.white, semanticLabel: 'Add Topic'),
          ),
        ),
        );
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _topicController.dispose();
    _messageSubscription?.cancel();
    super.dispose();
  }
}

// Additional UI Components for HomeScreen
class AddTopicDialog extends StatefulWidget {
  final TextEditingController controller;
  final Future<void> Function(String topicName) onAddTopic;

  const AddTopicDialog({
    super.key,
    required this.controller,
    required this.onAddTopic,
  });

  @override
  State<AddTopicDialog> createState() => _AddTopicDialogState();
}

class _AddTopicDialogState extends State<AddTopicDialog> {
  bool _isLoading = false;

  Future<void> _handleAddTopic() async {
    final topicName = widget.controller.text.trim();
    if (topicName.isEmpty || _isLoading) return;

    setState(() {
      _isLoading = true;
    });

    try {
      await widget.onAddTopic(topicName);
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: TerminalColors.background,
      title: const Text("New Topic", style: TextStyle(color: TerminalColors.purple)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TerminalTextField(
            label: "TOPIC NAME",
            hintText: "Enter topic name",
            controller: widget.controller,
            maxLines: 1,
          ),
          const SizedBox(height: AppConstants.smallPadding),
          const Text(
            "Topics are used to organize your messages.\nExamples: general, alerts, dev-team",
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: Text(
            "CANCEL",
            style: TextStyle(color: _isLoading ? Colors.grey.withValues(alpha: 0.5) : Colors.grey),
          ),
        ),
        TextButton(
          onPressed: _isLoading ? null : _handleAddTopic,
          child: _isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(TerminalColors.purple),
                  ),
                )
              : const Text("ADD", style: TextStyle(color: TerminalColors.purple)),
        ),
      ],
    );
  }
}

class TopicList extends StatelessWidget {
  final List<String> topics;
  final Map<String, int> unreadCounts;
  final Function(String) onTopicTap;
  final Function(String) onTopicLongPress;

  const TopicList({
    super.key,
    required this.topics,
    required this.unreadCounts,
    required this.onTopicTap,
    required this.onTopicLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: topics.length,
      itemBuilder: (context, index) {
        final topic = topics[index];
        final unreadCount = unreadCounts[topic] ?? 0;
        return Container(
          margin: const EdgeInsets.symmetric(
            horizontal: AppConstants.defaultPadding,
            vertical: AppConstants.smallPadding,
          ),
          child: TerminalCard(
            padding: EdgeInsets.zero,
            child: InkWell(
              onTap: () => onTopicTap(topic),
              onLongPress: () => onTopicLongPress(topic),
              borderRadius: BorderRadius.circular(AppConstants.borderRadius),
              child: Padding(
                padding: const EdgeInsets.all(AppConstants.defaultPadding),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  "#$topic",
                                  style: const TextStyle(
                                    color: TerminalColors.text,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (unreadCount > 0)
                                UnreadBadge(
                                  count: unreadCount,
                                  semanticLabel: '$unreadCount unread messages in $topic',
                                ),
                            ],
                          ),
                          const SizedBox(height: AppConstants.smallPadding),
                          Text(
                            unreadCount > 0
                                ? '$unreadCount unread message${unreadCount == 1 ? '' : 's'}'
                                : 'No new messages',
                            style: TextStyle(
                              color: unreadCount > 0 ? TerminalColors.purple : Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppConstants.smallPadding),
                    const Icon(
                      Icons.chevron_right,
                      color: TerminalColors.text,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, appState, child) {
        final isFirstRun = appState.isFirstRun;
        final firstRunManager = appState.firstRunManager;
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(AppConstants.largePadding),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isFirstRun ? Icons.waving_hand : Icons.topic_outlined,
                  size: 64,
                  color: isFirstRun ? TerminalColors.purple : TerminalColors.text.withValues(alpha: 0.5),
                ),
                const SizedBox(height: AppConstants.defaultPadding),
                Text(
                  isFirstRun ? firstRunManager.getFirstRunTitle() : "No topics yet",
                  style: const TextStyle(
                    color: TerminalColors.text,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppConstants.smallPadding),
                Text(
                  isFirstRun ? firstRunManager.getFirstRunSubtitle() : "Add your first topic to start receiving messages",
                  style: const TextStyle(
                    color: TerminalColors.text,
                    fontSize: 14,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (isFirstRun) ...[
                  const SizedBox(height: AppConstants.defaultPadding),
                  Container(
                    padding: const EdgeInsets.all(AppConstants.defaultPadding),
                    decoration: BoxDecoration(
                      color: TerminalColors.purple.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(AppConstants.borderRadius),
                      border: Border.all(
                        color: TerminalColors.purple.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      firstRunManager.getFirstRunGuidanceText(),
                      style: const TextStyle(
                        color: TerminalColors.text,
                        fontSize: 12,
                        height: 1.4,
                      ),
                      textAlign: TextAlign.left,
                    ),
                  ),
                ],
                const SizedBox(height: AppConstants.defaultPadding),
                TerminalButton(
                  text: isFirstRun ? firstRunManager.getFirstRunActionText() : "ADD TOPIC",
                  onPressed: () {
                    // Find the parent HomeScreen and trigger its add topic dialog
                    final homeScreen = context.findAncestorStateOfType<_HomeScreenState>();
                    if (homeScreen != null) {
                      homeScreen.showAddTopicDialog();
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
