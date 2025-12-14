import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../models/firebase_config.dart';
import 'database_service.dart';
import 'error_service.dart';

class FirebaseService {
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();

  bool _isInitialized = false;
  final ErrorService _errorService = ErrorService();

  Future<void> initialize(FirebaseConfig config) async {
    if (_isInitialized) return;

    try {
      // Check if already initialized to avoid errors
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: FirebaseOptions(
            apiKey: config.apiKey,
            appId: config.appId,
            messagingSenderId: config.messagingSenderId,
            projectId: config.projectId,
          ),
        );
      }
      _isInitialized = true;
    } catch (e, stackTrace) {
      _errorService.logFirebaseError(
        e as FirebaseException,
        context: 'Firebase initialization failed',
      );
      _errorService.logError(
        ErrorType.firebase,
        'Failed to initialize Firebase: ${e.toString()}',
        originalError: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  Future<bool> requestPermission() async {
    try {
      FirebaseMessaging messaging = FirebaseMessaging.instance;
      NotificationSettings settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      
      final granted = settings.authorizationStatus == AuthorizationStatus.authorized ||
                     settings.authorizationStatus == AuthorizationStatus.provisional;
      
      if (!granted) {
        _errorService.logError(
          ErrorType.permission,
          'Firebase messaging permission denied',
          stackTrace: StackTrace.current,
        );
      }
      
      return granted;
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.permission,
        'Failed to request Firebase permission: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      return false;
    }
  }

  Future<void> subscribeToTopic(String topic) async {
    try {
      await FirebaseMessaging.instance.subscribeToTopic(topic);
      _errorService.logError(
        ErrorType.unknown,
        'Successfully subscribed to topic: $topic',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logFirebaseError(
        e as FirebaseException,
        context: 'Failed to subscribe to topic: $topic',
      );
      rethrow;
    }
  }

  Future<void> unsubscribeFromTopic(String topic) async {
    try {
      await FirebaseMessaging.instance.unsubscribeFromTopic(topic);
      _errorService.logError(
        ErrorType.unknown,
        'Successfully unsubscribed from topic: $topic',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logFirebaseError(
        e as FirebaseException,
        context: 'Failed to unsubscribe from topic: $topic',
      );
      rethrow;
    }
  }

  Stream<RemoteMessage> get onMessage => FirebaseMessaging.onMessage;

  void initForegroundListener(DatabaseService databaseService) {
    // Note: This method is kept for backward compatibility
    // The actual message handling is now done through AppState and MessagePersistenceManager
    // This listener is redundant but maintained to avoid breaking existing code
    FirebaseMessaging.onMessage.listen(
      (RemoteMessage message) async {
        try {
          // Extract topic from "from" field: /topics/topicName
          String? topic;
          if (message.from != null && message.from!.startsWith("/topics/")) {
            topic = message.from!.replaceFirst("/topics/", "");
          }
          
          if (topic != null) {
            // Legacy fallback - this should not be reached in normal operation
            // as AppState now handles message persistence through MessagePersistenceManager
            await databaseService.saveMessage(message, topic);
          }
        } catch (e, stackTrace) {
          _errorService.logError(
            ErrorType.firebase,
            'Failed to handle foreground message in legacy listener: $e',
            originalError: e,
            stackTrace: stackTrace,
          );
        }
      },
      onError: (error) {
        _errorService.logFirebaseError(error, context: 'Foreground message listener (legacy)');
      },
    );
  }

  Future<void> disconnect() async {
    try {
      if (Firebase.apps.isNotEmpty) {
        await Firebase.app().delete();
        _isInitialized = false;
        _errorService.logError(
          ErrorType.unknown,
          'Firebase app disconnected successfully',
          logToConsole: false,
        );
      }
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.firebase,
        'Error deleting firebase app: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  bool get isInitialized => _isInitialized;
}
