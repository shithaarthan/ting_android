import 'package:flutter/material.dart';
import '../components/terminal_ui.dart';
import '../theme/terminal_theme.dart';

/// Demo screen to showcase LogoWidget functionality
/// This is for testing and demonstration purposes only
class LogoDemoScreen extends StatefulWidget {
  const LogoDemoScreen({super.key});

  @override
  State<LogoDemoScreen> createState() => _LogoDemoScreenState();
}

class _LogoDemoScreenState extends State<LogoDemoScreen> {
  bool _showErrorMessage = false;

  void _onLogoError() {
    setState(() {
      _showErrorMessage = true;
    });
    
    // Show snackbar for error feedback
    TerminalSnackBar.showError(
      context, 
      'Logo failed to load - showing fallback icon'
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: TerminalAppBar(
        title: 'Logo Widget Demo',
        leading: const CompactLogoWidget(), // Demo compact logo in app bar
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Text(
              'LogoWidget Showcase',
              style: TextStyle(
                color: TerminalColors.purple,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 32),
            
            // Standard LogoWidget
            const Text(
              'Standard Logo (120px)',
              style: TextStyle(color: TerminalColors.purple, fontSize: 16),
            ),
            const SizedBox(height: 16),
            LogoWidget(
              onError: _onLogoError,
            ),
            const SizedBox(height: 32),
            
            // Large LogoWidget
            const Text(
              'Large Logo (200px)',
              style: TextStyle(color: TerminalColors.purple, fontSize: 16),
            ),
            const SizedBox(height: 16),
            LogoWidget(
              size: 200.0,
              onError: _onLogoError,
            ),
            const SizedBox(height: 32),
            
            // Small LogoWidget
            const Text(
              'Small Logo (80px)',
              style: TextStyle(color: TerminalColors.purple, fontSize: 16),
            ),
            const SizedBox(height: 16),
            LogoWidget(
              size: 80.0,
              onError: _onLogoError,
            ),
            const SizedBox(height: 32),
            
            // Splash Logo with animation
            const Text(
              'Splash Logo with Animation (150px)',
              style: TextStyle(color: TerminalColors.purple, fontSize: 16),
            ),
            const SizedBox(height: 16),
            SplashLogoWidget(
              onError: _onLogoError,
            ),
            const SizedBox(height: 32),
            
            // Compact Logo
            const Text(
              'Compact Logo (32px)',
              style: TextStyle(color: TerminalColors.purple, fontSize: 16),
            ),
            const SizedBox(height: 16),
            CompactLogoWidget(
              onError: _onLogoError,
            ),
            const SizedBox(height: 32),
            
            // Logo without fallback (for testing error handling)
            const Text(
              'Logo without Fallback (for error testing)',
              style: TextStyle(color: TerminalColors.purple, fontSize: 16),
            ),
            const SizedBox(height: 16),
            LogoWidget(
              showFallback: false,
              onError: _onLogoError,
            ),
            const SizedBox(height: 32),
            
            // Error status
            if (_showErrorMessage)
              TerminalCard(
                child: Column(
                  children: [
                    const Icon(
                      Icons.warning,
                      color: Colors.orange,
                      size: 32,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Logo Error Detected',
                      style: TextStyle(
                        color: Colors.orange,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'One or more logos failed to load and triggered the error callback.',
                      style: TextStyle(color: TerminalColors.text),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            
            const SizedBox(height: 32),
            
            // Action buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                TerminalButton(
                  text: 'Reset Errors',
                  onPressed: () {
                    setState(() {
                      _showErrorMessage = false;
                    });
                  },
                ),
                TerminalButton(
                  text: 'Back',
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
