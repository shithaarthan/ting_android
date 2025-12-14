import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/firebase_config.dart';
import 'error_service.dart';
import '../constants/app_constants.dart';

class StorageService {
  final _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
    ),
  );
  
  final ErrorService _errorService = ErrorService();

  Future<void> saveConfig(FirebaseConfig config) async {
    try {
      final jsonString = jsonEncode(config.toJson());
      await _storage.write(key: AppConstants.storageKeyConfig, value: jsonString);
      
      _errorService.logError(
        ErrorType.unknown,
        'Firebase config saved successfully',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to save Firebase config: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  Future<FirebaseConfig?> getConfig() async {
    try {
      final jsonString = await _storage.read(key: AppConstants.storageKeyConfig);
      if (jsonString == null) return null;
      
      final configMap = jsonDecode(jsonString);
      return FirebaseConfig.fromJson(configMap);
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to load Firebase config: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  Future<void> clearConfig() async {
    try {
      await _storage.delete(key: AppConstants.storageKeyConfig);
      
      _errorService.logError(
        ErrorType.unknown,
        'Firebase config cleared successfully',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to clear Firebase config: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> saveTopics(List<String> topics) async {
    try {
      final jsonString = jsonEncode(topics);
      await _storage.write(key: AppConstants.storageKeyTopics, value: jsonString);
      
      _errorService.logError(
        ErrorType.unknown,
        'Topics saved successfully',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to save topics: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  Future<List<String>> getTopics() async {
    try {
      final jsonString = await _storage.read(key: AppConstants.storageKeyTopics);
      if (jsonString == null) return [];
      
      final topicsList = jsonDecode(jsonString);
      if (topicsList is List && topicsList.every((item) => item is String)) {
        return List<String>.from(topicsList);
      } else {
        _errorService.logError(
          ErrorType.storage,
          'Invalid topics format in storage',
          stackTrace: StackTrace.current,
        );
        return [];
      }
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to load topics: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      return [];
    }
  }

  Future<void> setLastReadTime(String topic, int timestamp) async {
    try {
      final key = '${AppConstants.storageKeyLastRead}$topic';
      await _storage.write(key: key, value: timestamp.toString());
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to set last read time for topic $topic: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<int> getLastReadTime(String topic) async {
    try {
      final key = '${AppConstants.storageKeyLastRead}$topic';
      final String? timestamp = await _storage.read(key: key);
      
      if (timestamp != null && timestamp.isNotEmpty) {
        return int.parse(timestamp);
      }
      return 0;
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to get last read time for topic $topic: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      return 0;
    }
  }

  Future<void> clearAllData() async {
    try {
      await _storage.deleteAll();
      
      _errorService.logError(
        ErrorType.unknown,
        'All storage data cleared successfully',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to clear all storage data: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<bool> hasConfig() async {
    try {
      final config = await getConfig();
      return config != null;
    } catch (e) {
      return false;
    }
  }

  Future<void> backupData() async {
    try {
      final config = await getConfig();
      final topics = await getTopics();
      
      if (config != null) {
        final backup = {
          'config': config.toJson(),
          'topics': topics,
          'backupDate': DateTime.now().toIso8601String(),
        };
        
        await _storage.write(
          key: 'backup_data',
          value: jsonEncode(backup),
        );
      }
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to backup data: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  /// First-run management methods
  
  Future<bool> getFirstRunCompleted() async {
    try {
      final String? completed = await _storage.read(key: AppConstants.storageKeyFirstRun);
      return completed == 'true';
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to get first run status: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      return false;
    }
  }

  Future<void> setFirstRunCompleted(bool completed) async {
    try {
      await _storage.write(
        key: AppConstants.storageKeyFirstRun, 
        value: completed.toString(),
      );
      
      _errorService.logError(
        ErrorType.unknown,
        'First run status set to: $completed',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to set first run status: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  Future<void> clearAllReadTimes() async {
    try {
      // Get all keys and filter for read time keys
      final allKeys = await _storage.readAll();
      final readTimeKeys = allKeys.keys
          .where((key) => key.startsWith(AppConstants.storageKeyLastRead))
          .toList();
      
      // Delete all read time entries
      for (final key in readTimeKeys) {
        await _storage.delete(key: key);
      }
      
      _errorService.logError(
        ErrorType.unknown,
        'Cleared ${readTimeKeys.length} read time entries',
        logToConsole: false,
      );
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to clear read times: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  /// Generic string storage methods for error monitoring service
  
  Future<String?> getString(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to get string for key $key: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  Future<void> setString(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to set string for key $key: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  Future<void> remove(String key) async {
    try {
      await _storage.delete(key: key);
    } catch (e, stackTrace) {
      _errorService.logError(
        ErrorType.storage,
        'Failed to remove key $key: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
    }
  }
}
