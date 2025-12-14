import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/firebase_config.dart';
import '../services/storage_service.dart';
import '../services/firebase_service.dart';
import '../services/error_service.dart';
import '../services/first_run_manager.dart';
import '../constants/app_constants.dart';
import '../components/terminal_ui.dart';
import '../theme/terminal_theme.dart';
import 'home_screen.dart';

class ScanConfigScreen extends StatefulWidget {
  const ScanConfigScreen({super.key});

  @override
  State<ScanConfigScreen> createState() => _ScanConfigScreenState();
}

class _ScanConfigScreenState extends State<ScanConfigScreen> {
  bool _isScanning = true;
  bool _hasPermission = false;
  String? _errorMessage;
  String _statusMessage = AppConstants.loadingWaiting;
  MobileScannerController? _cameraController;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    try {
      // Request camera permission
      final permission = await Permission.camera.request();
      if (permission.isGranted) {
        setState(() {
          _hasPermission = true;
          _statusMessage = AppConstants.loadingWaiting;
        });
        _cameraController = MobileScannerController();
      } else {
        setState(() {
          _errorMessage = "Camera permission required for QR scanning";
          _statusMessage = "Permission denied";
        });
      }
    } catch (e, stackTrace) {
      ErrorService().logError(
        ErrorType.permission,
        'Failed to initialize camera: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      setState(() {
        _errorMessage = "Failed to initialize camera";
        _statusMessage = "Camera initialization failed";
      });
    }
  }

  void _onDetect(BarcodeCapture capture) async {
    if (!_isScanning || !_hasPermission) return;
    
    final List<Barcode> barcodes = capture.barcodes;
    for (final barcode in barcodes) {
      if (barcode.rawValue != null) {
        await _processBarcode(barcode.rawValue!);
        break; // Process only first valid barcode
      }
    }
  }

  Future<void> _processBarcode(String rawValue) async {
    if (!_isScanning) return;
    
    setState(() {
      _isScanning = false;
      _statusMessage = "Processing configuration...";
    });

    try {
      final jsonMap = jsonDecode(rawValue);
      
      // Validate required keys
      if (!jsonMap.containsKey('apiKey') || !jsonMap.containsKey('projectId')) {
        throw Exception("Missing required Firebase configuration keys");
      }

      final config = FirebaseConfig.fromJson(jsonMap);
      
      // Initialize Firebase
      await FirebaseService().initialize(config);
      
      // Save Config
      await StorageService().saveConfig(config);
      
      // Mark first run as complete after successful QR scan
      final firstRunManager = FirstRunManager();
      await firstRunManager.markFirstRunComplete();
      
      setState(() {
        _statusMessage = "Configuration saved successfully";
      });

      // Show success message briefly before navigating
      await Future.delayed(const Duration(seconds: 1));

      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const HomeScreen()),
        );
      }
    } catch (e, stackTrace) {
      ErrorService().logError(
        ErrorType.validation,
        'Invalid QR code configuration: $e',
        originalError: e,
        stackTrace: stackTrace,
      );
      
      setState(() {
        _errorMessage = "Invalid Configuration: ${e.toString()}";
        _statusMessage = "Configuration failed";
        _isScanning = true; // Allow retry
      });
      
      // Reset error message after delay
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() {
            _errorMessage = null;
            _statusMessage = AppConstants.loadingWaiting;
          });
        }
      });
    }
  }

  void _retryScanning() {
    setState(() {
      _isScanning = true;
      _errorMessage = null;
      _statusMessage = AppConstants.loadingWaiting;
    });
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: TerminalAppBar(
        title: "> SCAN_CONFIG",
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, semanticLabel: 'Back'),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Column(
        children: [
          // Camera section
          Expanded(
            flex: 5,
            child: _hasPermission
                ? Stack(
                    children: [
                      MobileScanner(
                        controller: _cameraController,
                        onDetect: _onDetect,
                      ),
                      _buildScannerOverlay(),
                    ],
                  )
                : _buildPermissionDenied(),
          ),
          
          // Status section
          Expanded(
            flex: 2,
            child: _buildStatusSection(),
          ),
        ],
      ),
    );
  }

  Widget _buildScannerOverlay() {
    return Stack(
      children: [
        // Scanning area overlay
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(
                color: TerminalColors.purple,
                width: 3,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            margin: const EdgeInsets.all(50),
          ),
        ),
        // Corner indicators
        Positioned(
          top: 50,
          left: 50,
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              border: Border.all(
                color: TerminalColors.purple,
                width: 3,
              ),
              borderRadius: BorderRadius.zero,
            ),
          ),
        ),
        Positioned(
          top: 50,
          right: 50,
          child: Transform.rotate(
            angle: 90 * 3.14159 / 180,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                border: Border.all(
                  color: TerminalColors.purple,
                  width: 3,
                ),
                borderRadius: BorderRadius.zero,
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 50,
          left: 50,
          child: Transform.rotate(
            angle: 270 * 3.14159 / 180,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                border: Border.all(
                  color: TerminalColors.purple,
                  width: 3,
                ),
                borderRadius: BorderRadius.zero,
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 50,
          right: 50,
          child: Transform.rotate(
            angle: 180 * 3.14159 / 180,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                border: Border.all(
                  color: TerminalColors.purple,
                  width: 3,
                ),
                borderRadius: BorderRadius.zero,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPermissionDenied() {
    return Container(
      color: TerminalColors.background,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.camera_alt_outlined,
              size: 64,
              color: TerminalColors.purple,
            ),
            const SizedBox(height: AppConstants.defaultPadding),
            const Text(
              "Camera Permission Required",
              style: TextStyle(
                color: TerminalColors.text,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppConstants.smallPadding),
            const Text(
              "Please grant camera access to scan QR codes",
              style: TextStyle(
                color: TerminalColors.text,
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppConstants.defaultPadding),
            TerminalButton(
              text: "Grant Permission",
              onPressed: () {
                openAppSettings();
              },
              width: 200,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusSection() {
    return Container(
      color: TerminalColors.background,
      padding: const EdgeInsets.all(AppConstants.defaultPadding),
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "STATUS: $_statusMessage",
            style: const TextStyle(
              color: TerminalColors.purple,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: AppConstants.defaultPadding),
          const Text(
            "Scan a QR code containing the Firebase configuration JSON.\n\n"
            "The QR code should contain keys like:\n"
            "• apiKey\n"
            "• projectId\n"
            "• messagingSenderId\n"
            "• appId",
            style: TextStyle(
              color: TerminalColors.text,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: AppConstants.defaultPadding),
            TerminalCard(
              child: Row(
                children: [
                  const Icon(Icons.error, color: Colors.red, size: 20),
                  const SizedBox(width: AppConstants.smallPadding),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                  ),
                  if (_isScanning) ...[
                    const SizedBox(width: AppConstants.smallPadding),
                    TerminalButton(
                      text: "RETRY",
                      onPressed: _retryScanning,
                      backgroundColor: Colors.orange,
                      width: 80,
                      height: 32,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
