import 'package:logger/logger.dart';

class AppLogger {
  static final Logger _logger = Logger(
    printer: PrettyPrinter(
      methodCount: 0, // Number of method calls to be displayed
      errorMethodCount: 5, // Number of method calls if stacktrace is provided
      lineLength: 80, // Width of the output
      colors: true, // Colorful log messages
      printEmojis: true, // Print an emoji for each log message
    ),
  );

  /// Log a message at level [Level.debug].
  static void d(dynamic message) {
    _logger.d(message);
  }

  /// Log a message at level [Level.info].
  static void i(dynamic message) {
    _logger.i(message);
  }

  /// Log a message at level [Level.warning].
  static void w(dynamic message) {
    _logger.w(message);
  }

  /// Log a message at level [Level.error].
  static void e(dynamic message, [dynamic error, StackTrace? stackTrace]) {
    _logger.e(message, error: error, stackTrace: stackTrace);
  }
}
