import 'dart:io';
import 'command_type.dart';

/// Parser module for the VM Translator.
///
/// Responsible for:
/// - Reading a .vm file
/// - Cleaning comments and whitespace
/// - Providing access to commands one by one
/// - Classifying each command and extracting its arguments
///
/// Usage:
///   final parser = Parser(path);
///   while (parser.advance()) {
///     var type = parser.commandType();
///     ...
///   }
class Parser {
  final List<String> _commands = [];
  int _currentIndex = -1;
  String? _currentCommand;

  /// Creates a parser for the given VM file path.
  /// Loads and preprocesses all commands into memory.
  Parser(String inputFilePath) {
    final file = File(inputFilePath);

    if (!file.existsSync()) {
      throw Exception('Input VM file does not exist: $inputFilePath');
    }

    final lines = file.readAsLinesSync();

    for (final line in lines) {
      final cleaned = _cleanLine(line);
      if (cleaned.isNotEmpty) {
        _commands.add(cleaned);
      }
    }
  }

  /// Removes comments (// ...) and trims whitespace.
  String _cleanLine(String line) {
    final commentIndex = line.indexOf('//');
    if (commentIndex != -1) {
      line = line.substring(0, commentIndex);
    }
    return line.trim();
  }

  /// Returns true if there are more commands to process.
  bool hasMoreCommands() {
    return _currentIndex + 1 < _commands.length;
  }

  /// Advances to the next command.
  /// Returns false if no more commands exist.
  bool advance() {
    if (!hasMoreCommands()) {
      return false;
    }

    _currentIndex++;
    _currentCommand = _commands[_currentIndex];
    return true;
  }

  /// Returns the current command string.
  /// Must call advance() before using.
  String get currentCommand {
    if (_currentCommand == null) {
      throw StateError('No current command. Call advance() first.');
    }
    return _currentCommand!;
  }

  /// Returns the type of the current VM command.
  CommandType commandType() {
    final parts = currentCommand.split(RegExp(r'\s+'));
    final command = parts[0];

    switch (command) {
      case 'push':
        return CommandType.push;
      case 'pop':
        return CommandType.pop;
      case 'add':
      case 'sub':
      case 'neg':
      case 'eq':
      case 'gt':
      case 'lt':
      case 'and':
      case 'or':
      case 'not':
        return CommandType.arithmetic;
      default:
        throw FormatException('Unknown VM command: $currentCommand');
    }
  }

  /// Returns the first argument of the command.
  ///
  /// - For arithmetic commands → returns the command itself (e.g. "add")
  /// - For push/pop → returns the segment (e.g. "constant")
  String arg1() {
    final type = commandType();
    final parts = currentCommand.split(RegExp(r'\s+'));

    if (type == CommandType.arithmetic) {
      return parts[0];
    }

    if (parts.length < 2) {
      throw FormatException('Missing arg1 in command: $currentCommand');
    }

    return parts[1];
  }

  /// Returns the second argument of the command (index).
  ///
  /// Only valid for push/pop commands.
  int arg2() {
    final type = commandType();

    if (type != CommandType.push &&
        type != CommandType.pop) {
      throw StateError(
        'arg2() should only be called for push or pop.',
      );
    }

    final parts = currentCommand.split(RegExp(r'\s+'));

    if (parts.length < 3) {
      throw FormatException('Missing arg2 in command: $currentCommand');
    }

    return int.parse(parts[2]);
  }
}