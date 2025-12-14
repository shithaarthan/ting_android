import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../lib/components/terminal_ui.dart';
import '../../lib/theme/terminal_theme.dart';

void main() {
  group('UnreadBadge Widget Tests', () {
    testWidgets('should not render when count is 0', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: terminalTheme(),
          home: const Scaffold(
            body: UnreadBadge(count: 0),
          ),
        ),
      );

      expect(find.byType(UnreadBadge), findsOneWidget);
      expect(find.text('0'), findsNothing);
    });

    testWidgets('should render count when greater than 0', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: terminalTheme(),
          home: const Scaffold(
            body: UnreadBadge(count: 5),
          ),
        ),
      );

      expect(find.text('5'), findsOneWidget);
    });

    testWidgets('should show 99+ for counts over 99', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: terminalTheme(),
          home: const Scaffold(
            body: UnreadBadge(count: 150),
          ),
        ),
      );

      expect(find.text('99+'), findsOneWidget);
    });

    testWidgets('should have proper semantic label', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: terminalTheme(),
          home: const Scaffold(
            body: UnreadBadge(
              count: 3,
              semanticLabel: '3 unread messages in general',
            ),
          ),
        ),
      );

      final semantics = tester.getSemantics(find.byType(UnreadBadge));
      expect(semantics.label, contains('3 unread messages in general'));
    });

    testWidgets('should use custom colors when provided', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: terminalTheme(),
          home: const Scaffold(
            body: UnreadBadge(
              count: 2,
              backgroundColor: Colors.red,
              textColor: Colors.yellow,
            ),
          ),
        ),
      );

      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(UnreadBadge),
          matching: find.byType(Container),
        ),
      );
      
      final decoration = container.decoration as BoxDecoration;
      expect(decoration.color, equals(Colors.red));
    });

    testWidgets('should use default terminal colors when not specified', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: terminalTheme(),
          home: const Scaffold(
            body: UnreadBadge(count: 1),
          ),
        ),
      );

      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(UnreadBadge),
          matching: find.byType(Container),
        ),
      );
      
      final decoration = container.decoration as BoxDecoration;
      expect(decoration.color, equals(TerminalColors.purple));
    });
  });
}