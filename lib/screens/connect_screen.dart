import 'package:flutter/material.dart';
import '../theme/terminal_theme.dart';
import '../constants/app_constants.dart';
import '../components/terminal_ui.dart';
import 'scan_config_screen.dart';

class ConnectScreen extends StatelessWidget {
  const ConnectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TerminalColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppConstants.defaultPadding),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo with enhanced styling
                _buildLogo(),
                const SizedBox(height: AppConstants.largePadding),
                
                // App title
                Text(
                  AppConstants.appName,
                  style: const TextStyle(
                    color: TerminalColors.purple,
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2.0,
                    fontFamily: 'Courier New',
                  ),
                ),
                const SizedBox(height: AppConstants.smallPadding),
                
                // App description
                const Text(
                  "Terminal Interface for Notification Gathering",
                  style: TextStyle(
                    color: TerminalColors.text,
                    fontSize: 14,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppConstants.largePadding * 2),
                
                // Version info
                Text(
                  "Version ${AppConstants.appVersion}",
                  style: TextStyle(
                    color: TerminalColors.text.withOpacity(0.7),
                    fontSize: 12,
                    fontFamily: 'Courier New',
                  ),
                ),
                const SizedBox(height: AppConstants.largePadding),
                
                // Connect button
                TerminalButton(
                  text: "> CONNECT",
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const ScanConfigScreen(),
                      ),
                    );
                  },
                  width: 200,
                ),
                const SizedBox(height: AppConstants.defaultPadding),
                
                // Help text
                const Text(
                  "Scan a QR code to configure Firebase",
                  style: TextStyle(
                    color: TerminalColors.text,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogo() {
    return Container(
      height: 180,
      width: 180,
      decoration: BoxDecoration(
        border: Border.all(
          color: TerminalColors.purple.withOpacity(0.5),
          width: 2,
        ),
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            TerminalColors.purple.withOpacity(0.1),
            TerminalColors.purple.withOpacity(0.1),
          ],
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        child: Image.asset(
          'assets/logo.png',
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            // Enhanced fallback icon
            return Container(
              color: TerminalColors.background,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.terminal,
                    size: 64,
                    color: TerminalColors.purple,
                  ),
                  const SizedBox(height: AppConstants.smallPadding),
                  Text(
                    AppConstants.appName,
                    style: const TextStyle(
                      color: TerminalColors.purple,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Courier New',
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
