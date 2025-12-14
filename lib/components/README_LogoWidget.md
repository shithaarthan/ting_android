# LogoWidget Documentation

The LogoWidget is a reusable Flutter component designed to display the app logo with consistent sizing, error handling, and graceful fallback mechanisms.

## Features

- **Consistent Sizing**: Standardized logo display across the app
- **Error Handling**: Graceful fallback to terminal icon when logo fails to load
- **Loading States**: Optional loading indicator while logo loads
- **Responsive Design**: Multiple size variants for different contexts
- **Terminal Theme Integration**: Follows the app's terminal aesthetic

## Usage

### Basic LogoWidget

```dart
import 'package:ting/components/terminal_ui.dart';

// Default logo (120px)
LogoWidget()

// Custom size
LogoWidget(size: 200.0)

// With error callback
LogoWidget(
  onError: () {
    print('Logo failed to load');
  },
)
```

### Specialized Variants

#### SplashLogoWidget
For splash screens with enhanced loading states and animations:

```dart
SplashLogoWidget(
  size: 150.0,
  showPulseAnimation: true,
  onError: () {
    // Handle logo loading error
  },
)
```

#### CompactLogoWidget
For app bars and small spaces:

```dart
CompactLogoWidget(
  size: 32.0,
  onError: () {
    // Handle logo loading error
  },
)
```

## Parameters

### LogoWidget Parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `size` | `double` | `120.0` | Size of the logo widget |
| `showFallback` | `bool` | `true` | Whether to show fallback icon on error |
| `onError` | `VoidCallback?` | `null` | Callback when logo fails to load |
| `showLoadingIndicator` | `bool` | `true` | Show loading spinner while loading |
| `customFallbackIcon` | `IconData?` | `null` | Custom fallback icon |
| `fallbackIconColor` | `Color?` | `null` | Color for fallback icon |

### SplashLogoWidget Parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `size` | `double` | `150.0` | Size of the splash logo |
| `showPulseAnimation` | `bool` | `true` | Enable pulsing animation |
| `onError` | `VoidCallback?` | `null` | Callback when logo fails to load |

### CompactLogoWidget Parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `size` | `double` | `32.0` | Size of the compact logo |
| `onError` | `VoidCallback?` | `null` | Callback when logo fails to load |

## Error Handling

The LogoWidget implements comprehensive error handling:

1. **Asset Loading Errors**: Automatically falls back to terminal icon
2. **Error Logging**: Logs errors using the app's ErrorService
3. **Error Callbacks**: Notifies parent widgets of loading failures
4. **Graceful Degradation**: Continues to function even when logo is unavailable

## Fallback Behavior

When the logo asset fails to load:

1. The widget displays a terminal icon (or custom fallback icon)
2. The fallback is styled with a border matching the terminal theme
3. Error is logged to the ErrorService for debugging
4. Optional error callback is triggered for custom handling

## Integration with Terminal Theme

The LogoWidget follows the app's terminal theme:

- Uses `TerminalColors.purple` for borders and fallback icons
- Follows `AppConstants` for sizing and spacing
- Integrates with the existing error handling system
- Maintains consistent visual style with other terminal UI components

## Examples

### In App Bar
```dart
AppBar(
  leading: CompactLogoWidget(),
  title: Text('App Title'),
)
```

### In Splash Screen
```dart
Center(
  child: Column(
    children: [
      SplashLogoWidget(),
      Text('Loading...'),
    ],
  ),
)
```

### With Custom Error Handling
```dart
LogoWidget(
  size: 100.0,
  onError: () {
    TerminalSnackBar.showError(
      context, 
      'Logo unavailable - using fallback'
    );
  },
)
```

## Testing

The LogoWidget includes comprehensive unit tests covering:

- Default and custom sizing
- Error handling and fallback behavior
- Different widget variants
- Integration with terminal theme

Run tests with:
```bash
flutter test test/components/logo_widget_test.dart
```

## Requirements Satisfied

This implementation satisfies the following requirements:

- **1.1**: Logo displayed prominently during loading and throughout app
- **1.2**: Animated loading screen with logo
- **1.4**: Consistent logo usage across all screens

The LogoWidget provides a robust, reusable solution for logo display with proper error handling and terminal theme integration.