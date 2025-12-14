import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'dart:async';
import 'package:sqflite/sqflite.dart';
import '../services/firebase_service.dart';
import '../services/database_service.dart';
import '../services/storage_service.dart';
import '../services/error_service.dart';
import '../constants/app_constants.dart';
import '../components/terminal_ui.dart';
import '../state/app_state.dart';
import '../theme/terminal_theme.dart';

class LogScreen extends StatefulWidget {
  final String topic;
  const LogScreen({super.key, required this.topic});

  @override
  State<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends State<LogScreen> {
  final List<RemoteMessage> _messages = [];
  final ScrollController _scrollController = ScrollController();
  bool _isLoading = false;
  StreamSubscription<RemoteMessage>? _messageSubscription;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    setState(() => _isLoading = true);
    
    try {
      // Mark topic as read
      await _markAsRead();
      
      // Load existing messages
      await _loadMessages();
      
      // Setup real-time message listener
      _setupMessageListener();
      
    } catch (e, stackTrace) {
      ErrorService().logError(
        ErrorType.database,
        'Failed to initialize log screen: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _setupMessageListener() {
    _messageSubscription?.cancel();
    _messageSubscription = FirebaseService().onMessage.listen(
      (message) {
        if (_shouldProcessMessage(message)) {
          _addMessage(message);
        }
      },
      onError: (error) {
        ErrorService().logFirebaseError(error, context: 'LogScreen message listener');
      },
    );
  }

  bool _shouldProcessMessage(RemoteMessage message) {
    final messageTopic = _extractTopicFromMessage(message);
    if (messageTopic != null) {
      return messageTopic == widget.topic;
    }
    // Handle general topic (fallback for messages without topic)
    return widget.topic == 'general' && 
           (message.from == null || !message.from!.contains("/topics/"));
  }

  String? _extractTopicFromMessage(RemoteMessage message) {
    if (message.from != null && message.from!.startsWith("/topics/")) {
      return message.from!.replaceFirst("/topics/", "");
    }
    return null;
  }

Future<void> _markAsRead() async {
  try {
    final appState = context.read<AppState>();
    final now = DateTime.now().millisecondsSinceEpoch;
    
    // Mark as read in storage
    await appState.storageService.setLastReadTime(widget.topic, now);
    
    // Mark messages as read in database
    await appState.databaseService.markMessagesAsRead(widget.topic);
    
    // Update unread count manager
    await appState.unreadCountManager.markAsRead(widget.topic);
    
    // Refresh unread counts
    await appState.refreshUnreadCounts();
  } catch (e, stackTrace) {
    ErrorService().logError(
      ErrorType.storage,
      'Failed to mark topic as read: $e',
      originalError: e,
      stackTrace: stackTrace,
    );
  }
}

Future<void> _loadMessages() async {
  try {
    final appState = context.read<AppState>();
    final messages = await appState.databaseService
        .getMessages(widget.topic);
      
      setState(() {
        _messages.clear();
        for (var map in messages) {
          _messages.add(RemoteMessage(
            notification: RemoteNotification(
              title: map['title'],
              body: map['body'],
            ),
            sentTime: DateTime.fromMillisecondsSinceEpoch(map['timestamp']),
          ));
        }
      });
      
      _scrollToBottom();
    } catch (e, stackTrace) {
      ErrorService().logDatabaseError(
        e as DatabaseException,
        context: 'Failed to load messages for topic: ${widget.topic}',
      );
    }
  }

  void _addMessage(RemoteMessage message) {
    if (mounted) {
      setState(() {
        _messages.add(message);
      });
      _scrollToBottom();
      _markAsRead();
    }
  }

  Future<void> _clearChat() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: TerminalColors.background,
        title: const Text("Clear Chat?", style: TextStyle(color: Colors.orange)),
        content: Text(
          "Are you sure you want to clear all messages in #${widget.topic}?",
          style: const TextStyle(color: TerminalColors.text),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text("CANCEL", style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text("CLEAR", style: TextStyle(color: Colors.orange)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final appState = context.read<AppState>();
        await appState.databaseService.deleteMessages(widget.topic);
        
        if (mounted) {
          setState(() {
            _messages.clear();
          });
          // Refresh unread counts after clearing
          await appState.refreshUnreadCounts();
          TerminalSnackBar.showSuccess(
            context,
            'Chat cleared successfully',
          );
        }
      } catch (e, stackTrace) {
        ErrorService().logError(
          ErrorType.database,
          'Failed to clear chat: $e',
          originalError: e,
          stackTrace: stackTrace,
        );
        if (mounted) {
          TerminalSnackBar.showError(context, 'Failed to clear chat');
        }
      }
    }
  }

  void _deleteTopic() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: TerminalColors.background,
        title: const Text("Delete Topic?", style: TextStyle(color: Colors.red)),
        content: Text(
          "Are you sure you want to delete #${widget.topic}?",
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
    );

    if (confirm == true) {
      try {
        await context.read<AppState>().deleteTopic(widget.topic);
        
        if (mounted) {
          Navigator.of(context).pop(true); // Return true to signal deletion
          TerminalSnackBar.showSuccess(
            context,
            'Topic "${widget.topic}" deleted successfully',
          );
        }
      } catch (e, stackTrace) {
        ErrorService().logError(
          ErrorType.unknown,
          'Failed to delete topic: $e',
          originalError: e,
          stackTrace: stackTrace,
        );
        if (mounted) {
          TerminalSnackBar.showError(context, 'Failed to delete topic');
        }
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: AppConstants.scrollAnimationDuration,
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _formatTime(DateTime? time) {
    if (time == null) return "Now";
    final now = DateTime.now();
    final difference = now.difference(time);
    
    // Show relative time for recent messages
    if (difference.inMinutes < 1) {
      return "Just now";
    } else if (difference.inMinutes < 60) {
      return "${difference.inMinutes}m ago";
    } else if (difference.inHours < 24) {
      return "${difference.inHours}h ago";
    } else if (difference.inDays < 7) {
      return "${difference.inDays}d ago";
    } else {
      // For older messages, show date and time
      if (time.year == now.year && time.month == now.month && time.day == now.day) {
        return DateFormat('HH:mm').format(time);
      } else if (time.year == now.year) {
        return DateFormat('MMM dd, HH:mm').format(time);
      } else {
        return DateFormat('MMM dd, yyyy HH:mm').format(time);
      }
    }
  }

  static String _formatFullTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    if (timestamp.year == now.year && timestamp.month == now.month && timestamp.day == now.day) {
      return DateFormat('Today at HH:mm').format(timestamp);
    } else if (timestamp.year == now.year) {
      return DateFormat('MMM dd at HH:mm').format(timestamp);
    } else {
      return DateFormat('MMM dd, yyyy at HH:mm').format(timestamp);
    }
  }

  @override
  void dispose() {
    // Mark as read when leaving the screen
    _markAsRead().then((_) {
      // Refresh unread counts in parent after marking as read
      final appState = Provider.of<AppState>(context, listen: false);
      appState.refreshUnreadCounts();
    });
    _scrollController.dispose();
    _messageSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: TerminalAppBar(
        title: "[~] ${widget.topic}",
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, semanticLabel: 'Back'),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.clear_all, semanticLabel: 'Clear Chat'),
            onPressed: _clearChat,
            tooltip: 'Clear Chat',
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, semanticLabel: 'Delete Topic'),
            onPressed: _deleteTopic,
            tooltip: 'Delete Topic',
          ),
        ],
      ),
      body: LoadingOverlay(
        isLoading: _isLoading,
        loadingText: "Loading messages...",
        child: Column(
          children: [
            // Message count header
            Container(
              width: double.infinity,
              color: TerminalColors.purple.withOpacity(0.1),
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.defaultPadding,
                vertical: AppConstants.smallPadding,
              ),
              child: Text(
                "${_messages.length} message${_messages.length == 1 ? '' : 's'}",
                style: const TextStyle(
                  color: TerminalColors.purple,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            
            // Messages list
            Expanded(
              child: _messages.isEmpty
                  ? const EmptyMessagesState()
                  : MessageList(
                      messages: _messages,
                      scrollController: _scrollController,
                      formatTime: _formatTime,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class MessageList extends StatelessWidget {
  final List<RemoteMessage> messages;
  final ScrollController scrollController;
  final String Function(DateTime?) formatTime;

  const MessageList({
    super.key,
    required this.messages,
    required this.scrollController,
    required this.formatTime,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.all(AppConstants.defaultPadding),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final msg = messages[index];
        final title = msg.notification?.title ?? "unknown_user";
        final body = msg.notification?.body ?? "";
        final sentTime = msg.sentTime;
        
        return MessageItem(
          title: title,
          body: body,
          time: formatTime(sentTime),
          timestamp: sentTime,
          formatFullTimestamp: _LogScreenState._formatFullTimestamp,
        );
      },
    );
  }
}

class MessageItem extends StatelessWidget {
  final String title;
  final String body;
  final String time;
  final DateTime? timestamp;
  final String Function(DateTime) formatFullTimestamp;

  const MessageItem({
    super.key,
    required this.title,
    required this.body,
    required this.time,
    this.timestamp,
    required this.formatFullTimestamp,
  });

  @override
  Widget build(BuildContext context) {
    return TerminalCard(
      padding: const EdgeInsets.all(AppConstants.defaultPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Message header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "> ",
                style: TextStyle(
                  color: TerminalColors.purple,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: const TextStyle(fontSize: 14),
                    children: [
                      TextSpan(
                        text: title,
                        style: const TextStyle(
                          color: TerminalColors.purple,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      TextSpan(
                        text: " [$time]",
                        style: TextStyle(
                          color: TerminalColors.text.withOpacity(0.6),
                          fontSize: 11,
                          fontFamily: 'Courier New',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.smallPadding),
          
          // Message body
          Text(
            body,
            style: const TextStyle(
              color: TerminalColors.text,
              height: 1.5,
              fontSize: 14,
            ),
          ),
          
          // Full timestamp for older messages
          if (timestamp != null) ...[
            const SizedBox(height: AppConstants.smallPadding),
            Text(
              formatFullTimestamp(timestamp!),
              style: TextStyle(
                color: TerminalColors.text.withOpacity(0.5),
                fontSize: 10,
                fontFamily: 'Courier New',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class EmptyMessagesState extends StatelessWidget {
  const EmptyMessagesState({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.message_outlined,
            size: 64,
            color: TerminalColors.text.withOpacity(0.5),
          ),
          const SizedBox(height: AppConstants.defaultPadding),
          const Text(
            "No messages yet",
            style: TextStyle(
              color: TerminalColors.text,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: AppConstants.smallPadding),
          const Text(
            "Messages will appear here when they are received",
            style: TextStyle(
              color: TerminalColors.text,
              fontSize: 14,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
