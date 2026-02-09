// import 'package:flutter_dotenv/flutter_dotenv.dart'; // Deprecated due to security risks
import '../utils/app_logger.dart';

/// Configuration class for environment variables
class EnvConfig {
  static final EnvConfig _instance = EnvConfig._internal();

  factory EnvConfig() => _instance;
  static EnvConfig get instance => _instance;

  EnvConfig._internal();

  /// Initialize environment configuration
  Future<void> initialize() async {
    // No initialization needed for compile-time constants
    AppLogger.d('EnvConfig initialized (using compile-time constants)');
  }

  /// Stream Chat API Key
  String get streamChatApiKey =>
      const String.fromEnvironment('STREAM_CHAT_API_KEY',
          defaultValue: '3p9ta29qgesz'); // Fallback dev key

  /// Stream Chat API Secret
  // WARNING: Ideally secrets should not be client-side.
  // Verify this secret is absolutely required for client operation.
  // Using fromEnvironment makes it harder to extract than assets, but not impossible.
  String get streamChatApiSecret => const String.fromEnvironment(
      'STREAM_CHAT_API_SECRET',
      defaultValue:
          'u86jkvjzazmq9yf4fj4xgwt76bq8zyaqxwvazpxnyc2d9nxfdu56cq5rk9ec8xn3'); // Fallback dev secret
}
