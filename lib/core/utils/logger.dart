import 'package:logger/logger.dart';

/// Centralised logger. Always go through this — never call `print`.
final Logger _logger = Logger(
  printer: PrettyPrinter(
    methodCount: 0,
    colors: true,
    printEmojis: false,
    dateTimeFormat: DateTimeFormat.onlyTimeAndSinceStart,
  ),
);

class AppLogger {
  const AppLogger._();

  static void debug(String tag, String message) =>
      _logger.d('[$tag] $message');

  static void info(String tag, String message) =>
      _logger.i('[$tag] $message');

  static void warn(String tag, String message) =>
      _logger.w('[$tag] $message');

  static void error(String tag, Object error, [StackTrace? stack]) =>
      _logger.e('[$tag] $error', error: error, stackTrace: stack);
}
