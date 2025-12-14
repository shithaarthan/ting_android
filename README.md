# Ting - Terminal Notification Monitor

A lightweight, terminal-style Flutter app for monitoring Firebase Cloud Messaging (FCM) notifications.

## 📥 Download

**[Download Latest APK](https://github.com/shithaarthan/ting_android/releases/latest/download/app-release.apk)**

## ✨ Features

- **Dynamic Configuration**: Connect to any Firebase project by scanning a QR code
- **Terminal Aesthetic**: Hacker/Cyberpunk dark mode with monospaced fonts
- **Real-time Monitoring**: View notifications as they arrive in a log-style interface
- **Topic Subscription**: Subscribe to specific FCM topics
- **Unread Count Badges**: WhatsApp-style unread message indicators

## 🚀 Setup Instructions

### 1. Firebase Configuration (QR Code)

To connect the app to your Firebase project, generate a QR code containing your project's configuration:

```json
{
  "apiKey": "YOUR_API_KEY",
  "appId": "YOUR_APP_ID",
  "projectId": "YOUR_PROJECT_ID",
  "messagingSenderId": "YOUR_MESSAGING_SENDER_ID"
}
```

Find these values in: **Firebase Console → Project Settings → General → Your Apps → SDK Setup and Configuration**

### 2. Build from Source

```bash
flutter pub get
flutter build apk --release
```

## 📱 Usage

1. **Scan**: On first launch, scan the QR code with your Firebase config
2. **Home**: View subscribed topics with unread message counts
3. **Log**: Tap a topic to view the real-time log of notifications
4. **Disconnect**: Tap the power icon to disconnect and reset the app

## 🛠️ Tech Stack

- Flutter 3.x
- Firebase Cloud Messaging
- SQLite for local message storage
- Provider for state management

## 📄 License

MIT License
