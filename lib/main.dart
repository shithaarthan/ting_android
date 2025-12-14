import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:provider/provider.dart';
import 'screens/splash_screen.dart';
import 'theme/terminal_theme.dart';
import 'state/app_state.dart';
import 'services/loading_state_manager.dart';
import 'services/database_service.dart';
import 'services/firebase_service.dart';
import 'services/error_service.dart';
import 'services/error_recovery_service.dart';
import 'services/error_monitoring_service.dart';
import 'services/notification_manager.dart';
import 'constants/app_constants.dart';

// Global notification plugin
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  final errorService = ErrorService();
  final recoveryService = ErrorRecoveryService();
  
  try {
    await Firebase.initializeApp();
    
    // Extract topic
    String? topic;
    if (message.from != null && message.from!.startsWith("/topics/")) {
      topic = message.from!.replaceFirst("/topics/", "");
    }
    
    if (topic == null) {
      errorService.logError(
        ErrorType.firebase,
        'Cannot extract topic from background message: ${message.from}',
        component: 'BackgroundMessageHandler',
        severity: ErrorSeverity.medium,
        context: {'messageId': message.messageId, 'from': message.from},
      );
      return;
    }
    
    // Save to DB with retry mechanism
    await recoveryService.scheduleRetry(
      'background_message_save_$topic',
      () async {
        await DatabaseService().saveMessage(message, topic!);
        errorService.logError(
          ErrorType.unknown,
          'Background message saved successfully for topic: $topic',
          component: 'BackgroundMessageHandler',
          severity: ErrorSeverity.low,
          logToConsole: false,
        );
      },
      maxAttempts: 3,
    );

    // Use NotificationManager for smart background notifications
    // Only show LOCAL notification if FCM didn't already show one
    // FCM auto-shows notification when message has a 'notification' payload
    if (message.notification == null) {
      // Data-only message - we need to show the notification ourselves
      final notificationManager = NotificationManager();
      await notificationManager.initialize();
      
      await recoveryService.scheduleRetry(
        'background_notification_$topic',
        () async {
          await notificationManager.showBackgroundNotification(message, topic!);
          errorService.logError(
            ErrorType.unknown,
            'Background notification shown for data-only message: $topic',
            component: 'BackgroundMessageHandler',
            severity: ErrorSeverity.low,
            logToConsole: false,
          );
        },
        maxAttempts: 2,
      );
    } else {
      // FCM already showed the notification, just log it
      errorService.logError(
        ErrorType.unknown,
        'Skipping local notification - FCM already displayed one for topic: $topic',
        component: 'BackgroundMessageHandler',
        severity: ErrorSeverity.low,
        logToConsole: false,
      );
    }
    
  } catch (e, stackTrace) {
    errorService.logError(
      ErrorType.firebase,
      'Background message handler failed: $e',
      originalError: e,
      stackTrace: stackTrace,
      component: 'BackgroundMessageHandler',
      severity: ErrorSeverity.high,
      context: {
        'messageId': message.messageId,
        'from': message.from,
        'hasNotification': message.notification != null,
        'dataKeys': message.data.keys.toList(),
      },
    );
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize error handling services first
  final errorService = ErrorService();
  final recoveryService = ErrorRecoveryService();
  final monitoringService = ErrorMonitoringService();
  
  try {
    // Initialize error handling services
    recoveryService.initialize();
    await monitoringService.initialize();
    
    // Initialize Local Notifications
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings initializationSettings =
        InitializationSettings(android: initializationSettingsAndroid);
        
    await flutterLocalNotificationsPlugin.initialize(initializationSettings);

    // Register Background Handler
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ));
    
    errorService.logError(
      ErrorType.unknown,
      'App initialization completed successfully',
      component: 'main',
      severity: ErrorSeverity.low,
      logToConsole: false,
    );
    
    runApp(const TingApp());
  } catch (e, stackTrace) {
    errorService.logError(
      ErrorType.unknown,
      'App initialization failed: $e',
      originalError: e,
      stackTrace: stackTrace,
      component: 'main',
      severity: ErrorSeverity.critical,
    );
    // Still run the app but show error state
    runApp(const TingApp());
  }
}

class TingApp extends StatefulWidget {
  const TingApp({super.key});

  @override
  State<TingApp> createState() => _TingAppState();
}

class _TingAppState extends State<TingApp> with WidgetsBindingObserver {
  final NotificationManager _notificationManager = NotificationManager();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Initialize notification manager
    _notificationManager.initialize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _notificationManager.updateAppLifecycleState(state);
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppState()),
        ChangeNotifierProvider(create: (_) => LoadingStateManager()),
      ],
      child: MaterialApp(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: terminalTheme(),
        home: const SplashScreen(),
        builder: (context, child) {
          // Global error handler for uncaught errors
          ErrorWidget.builder = (FlutterErrorDetails details) {
            ErrorService().logError(
              ErrorType.unknown,
              'Uncaught error: ${details.exception}',
              stackTrace: details.stack,
            );
            
            return Scaffold(
              backgroundColor: TerminalColors.background,
              body: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: TerminalColors.purple,
                      size: 64,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Something went wrong',
                      style: TextStyle(
                        color: TerminalColors.text,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'The app encountered an unexpected error.',
                      style: TextStyle(
                        color: TerminalColors.text,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () {
                        SystemNavigator.pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TerminalColors.purple,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Close App'),
                    ),
                  ],
                ),
              ),
            );
          };
          return child ?? const SizedBox.shrink();
        },
      ),
    );
  }
}
