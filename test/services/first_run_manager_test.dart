import 'package:flutter_test/flutter_test.dart';
import 'package:ting/services/first_run_manager.dart';

void main() {
  group('FirstRunManager', () {
    late FirstRunManager firstRunManager;

    setUp(() {
      firstRunManager = FirstRunManager();
    });

    test('should provide correct guidance text for first run', () {
      final guidanceText = firstRunManager.getFirstRunGuidanceText();
      expect(guidanceText, contains('Welcome to Ting'));
      expect(guidanceText, contains('Tap the + button'));
      expect(guidanceText, contains('Topics help organize'));
      
      final actionText = firstRunManager.getFirstRunActionText();
      expect(actionText, equals('CREATE FIRST TOPIC'));
      
      final title = firstRunManager.getFirstRunTitle();
      expect(title, equals('Welcome to Ting'));
      
      final subtitle = firstRunManager.getFirstRunSubtitle();
      expect(subtitle, contains('Create your first topic'));
    });
  });
}