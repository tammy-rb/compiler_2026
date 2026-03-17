import 'dart:io';
import 'command_type.dart';

/// CodeWriter module for the VM Translator.
///
/// Responsible for:
/// - Opening the output .asm file
/// - Translating parsed VM commands into Hack assembly code
/// - Writing the generated assembly lines to the output file
///
/// At this stage, this module supports:
/// - arithmetic commands: add, sub, neg, eq
/// - push constant
///
/// Other VM commands can be added later.
class CodeWriter {
  final IOSink _output;
  String _currentFileName = '';
  int _labelCounter = 0;

  /// Creates a writer for the output ASM file.
  CodeWriter(String outputFilePath)
      : _output = File(outputFilePath).openWrite();

  /// Sets the current VM file name.
  ///
  /// This is useful later for commands like static.
  void setFileName(String fileName) {
    _currentFileName = fileName;
    _writeComment('Translating VM file: $fileName');
  }

  /// Returns a unique numeric id for comparison labels.
  ///
  /// Used by commands like eq / gt / lt so labels will not collide.
  int _nextComparisonId() {
    return _labelCounter++;
  }

  /// Translates an arithmetic VM command into ASM code.
  void writeArithmetic(String command) {
    _writeComment('$arithmeticVmCommentPrefix $command');

    switch (command) {
        case 'add':
        _writeLines([
            '@SP',
            'AM=M-1', // SP-- , A=SP → points to y
            'D=M',    // D = y
            'A=A-1',  // A = SP-1 → points to x
            'M=M+D',  // x = x + y (store result in x position)
        ]);
        break;

        case 'sub':
        _writeLines([
            '@SP',
            'AM=M-1', // SP-- , A=SP → points to y
            'D=M',    // D = y
            'A=A-1',  // A = SP-1 → points to x
            'M=M-D',  // x = x - y
        ]);
        break;

        case 'neg':
        _writeLines([
            '@SP',
            'A=M-1',  // A = SP-1 → top element x
            'M=-M',   // x = -x
        ]);
        break;

        case 'eq':
            final id = _nextComparisonId();
            final trueLabel = 'EQ_TRUE$id';
            final endLabel = 'EQ_END$id';

            _writeLines([
                '@SP',
                'AM=M-1', // SP-- , A=SP → points to y
                'D=M',    // D = y
                'A=A-1',  // A = SP-1 → points to x
                'D=M-D',  // D = x - y

                '@$trueLabel',
                'D;JEQ',  // if (x - y == 0) → true

                '@SP',
                'A=M-1',  // go back to x position
                'M=0',    // false → 0

                '@$endLabel',
                '0;JMP',  // jump to end

                '($trueLabel)',
                '@SP',
                'A=M-1',  // go back to x position
                'M=-1',   // true → -1

                '($endLabel)',
            ]);
            break;
        case 'gt':
            final gtId = _nextComparisonId();
            final gtTrueLabel = 'GT_TRUE$gtId';
            final gtEndLabel = 'GT_END$gtId';

            _writeLines([
                '@SP',
                'AM=M-1', // SP-- , A=SP → points to y
                'D=M',    // D = y
                'A=A-1',  // A = SP-1 → points to x
                'D=M-D',  // D = x - y

                '@$gtTrueLabel',
                'D;JGT',  // if (x - y > 0) → true

                '@SP',
                'A=M-1',  // go back to x position
                'M=0',    // false → 0

                '@$gtEndLabel',
                '0;JMP',  // jump to end

                '($gtTrueLabel)',
                '@SP',
                'A=M-1',  // go back to x position
                'M=-1',   // true → -1

                '($gtEndLabel)',
            ]);
            break;

        case 'lt':
            final ltId = _nextComparisonId();
            final ltTrueLabel = 'LT_TRUE$ltId';
            final ltEndLabel = 'LT_END$ltId';

            _writeLines([
                '@SP',
                'AM=M-1', // SP-- , A=SP → points to y
                'D=M',    // D = y
                'A=A-1',  // A = SP-1 → points to x
                'D=M-D',  // D = x - y

                '@$ltTrueLabel',
                'D;JLT',  // if (x - y < 0) → true

                '@SP',
                'A=M-1',  // go back to x position
                'M=0',    // false → 0

                '@$ltEndLabel',
                '0;JMP',  // jump to end

                '($ltTrueLabel)',
                '@SP',
                'A=M-1',  // go back to x position
                'M=-1',   // true → -1

                '($ltEndLabel)',
            ]);
            break;

        case 'and':
            _writeLines([
                '@SP',
                'AM=M-1', // SP-- , A=SP → points to y
                'D=M',    // D = y
                'A=A-1',  // A = SP-1 → points to x
                'M=M&D',  // x = x & y (bitwise AND)
            ]);
            break;

        case 'or':
            _writeLines([
                '@SP',
                'AM=M-1', // SP-- , A=SP → points to y
                'D=M',    // D = y
                'A=A-1',  // A = SP-1 → points to x
                'M=M|D',  // x = x | y (bitwise OR)
            ]);
            break;

        case 'not':
            _writeLines([
                '@SP',
                'A=M-1',  // A = SP-1 → top element x
                'M=!M',   // x = !x (bitwise NOT)
            ]);
            break;

        default:
        throw UnimplementedError(
            'writeArithmetic is not implemented yet for command: $command',
        );
    }
    }

  /// Translates push/pop VM commands into ASM code.
  ///
  /// Currently supports only: push constant i
  void writePushPop(CommandType commandType, String segment, int index) {
    _writeComment('${commandType.name} $segment $index');

    if (commandType == CommandType.push) {
        switch (segment) {
            case 'constant':
                _writeLines([
                '@$index',
                'D=A',    // D = constant value
                '@SP',
                'A=M',    // A = next free stack cell
                'M=D',    // push constant onto stack
                '@SP',
                'M=M+1',  // SP++
                ]);
                break;

            case 'local':
                _writeLines([
                '@LCL',
                'A=M',    // A = local base address
                ..._advanceA(index),
                'D=M',    // D = local[index]
                '@SP',
                'A=M',    // A = next free stack cell
                'M=D',    // push value onto stack
                '@SP',
                'M=M+1',  // SP++
                ]);
                break;

            case 'argument':
                _writeLines([
                '@ARG',
                'A=M',    // A = argument base address
                ..._advanceA(index),
                'D=M',    // D = argument[index]
                '@SP',
                'A=M',    // A = next free stack cell
                'M=D',    // push value onto stack
                '@SP',
                'M=M+1',  // SP++
                ]);
                break;

            case 'this':
                _writeLines([
                '@THIS',
                'A=M',    // A = this base address
                ..._advanceA(index),
                'D=M',    // D = this[index]
                '@SP',
                'A=M',    // A = next free stack cell
                'M=D',    // push value onto stack
                '@SP',
                'M=M+1',  // SP++
                ]);
                break;

            case 'that':
                _writeLines([
                '@THAT',
                'A=M',    // A = that base address
                ..._advanceA(index),
                'D=M',    // D = that[index]
                '@SP',
                'A=M',    // A = next free stack cell
                'M=D',    // push value onto stack
                '@SP',
                'M=M+1',  // SP++
                ]);
                break;

            case 'temp':
                if (index < 0 || index > 7) {
                    throw ArgumentError('temp segment index must be between 0 and 7');
                }
                _writeLines([
                '@${5 + index}',
                'D=M',    // D = temp[index]
                '@SP',
                'A=M',    // A = next free stack cell
                'M=D',    // push value onto stack
                '@SP',
                'M=M+1',  // SP++
                ]);
                break;

            case 'pointer':
                if (index == 0) {
                _writeLines([
                    '@THIS',
                    'D=M',    // D = THIS
                    '@SP',
                    'A=M',    // A = next free stack cell
                    'M=D',    // push THIS onto stack
                    '@SP',
                    'M=M+1',  // SP++
                ]);
                } else if (index == 1) {
                _writeLines([
                    '@THAT',
                    'D=M',    // D = THAT
                    '@SP',
                    'A=M',    // A = next free stack cell
                    'M=D',    // push THAT onto stack
                    '@SP',
                    'M=M+1',  // SP++
                ]);
                } else {
                    throw ArgumentError('pointer index must be 0 or 1');
                }
                break;

            case 'static':
                _writeLines([
                '@$_currentFileName.$index',
                'D=M',    // D = static[index]
                '@SP',
                'A=M',    // A = next free stack cell
                'M=D',    // push value onto stack
                '@SP',
                'M=M+1',  // SP++
                ]);
                break;

            default:
                throw UnimplementedError(
                'push for segment "$segment" is not implemented yet.',
                );
            }
        } else if (commandType == CommandType.pop) {
        switch (segment) {
            case 'constant':
                throw ArgumentError('pop constant is not a valid VM command');

            case 'local':
                _writeLines([
                '@SP',
                'A=M-1',  // A = top stack cell
                'D=M',    // D = popped value

                '@LCL',
                'A=M',    // A = local base address
                ..._advanceA(index),
                'M=D',    // local[index] = popped value

                '@SP',
                'M=M-1',  // SP--
                ]);
                break;

            case 'argument':
                _writeLines([
                '@SP',
                'A=M-1',  // A = top stack cell
                'D=M',    // D = popped value

                '@ARG',
                'A=M',    // A = argument base address
                ..._advanceA(index),
                'M=D',    // argument[index] = popped value

                '@SP',
                'M=M-1',  // SP--
                ]);
                break;

            case 'this':
                _writeLines([
                '@SP',
                'A=M-1',  // A = top stack cell
                'D=M',    // D = popped value

                '@THIS',
                'A=M',    // A = this base address
                ..._advanceA(index),
                'M=D',    // this[index] = popped value

                '@SP',
                'M=M-1',  // SP--
                ]);
                break;

            case 'that':
                _writeLines([
                '@SP',
                'A=M-1',  // A = top stack cell
                'D=M',    // D = popped value

                '@THAT',
                'A=M',    // A = that base address
                ..._advanceA(index),
                'M=D',    // that[index] = popped value

                '@SP',
                'M=M-1',  // SP--
                ]);
                break;

            case 'temp':
                _writeLines([
                '@SP',
                'A=M-1',     // A = top stack cell
                'D=M',       // D = popped value
                '@${5 + index}',
                'M=D',       // temp[index] = popped value
                '@SP',
                'M=M-1',     // SP--
                ]);
                break;

            case 'pointer':
                if (index == 0) {
                _writeLines([
                    '@SP',
                    'A=M-1',  // A = top stack cell
                    'D=M',    // D = popped value
                    '@THIS',
                    'M=D',    // THIS = popped value
                    '@SP',
                    'M=M-1',  // SP--
                ]);
                } else if (index == 1) {
                _writeLines([
                    '@SP',
                    'A=M-1',  // A = top stack cell
                    'D=M',    // D = popped value
                    '@THAT',
                    'M=D',    // THAT = popped value
                    '@SP',
                    'M=M-1',  // SP--
                ]);
                } else {
                throw ArgumentError('pointer index must be 0 or 1');
                }
                break;

            case 'static':
                _writeLines([
                '@SP',
                'A=M-1',               // A = top stack cell
                'D=M',                 // D = popped value
                '@$_currentFileName.$index',
                'M=D',                 // static[index] = popped value
                '@SP',
                'M=M-1',               // SP--
                ]);
                break;

            default:
                throw UnimplementedError(
                'pop for segment "$segment" is not implemented yet.',
                );
            }
        } else {
            throw ArgumentError(
            'writePushPop accepts only CommandType.push or CommandType.pop',
            );
        }
    }

    /// Generate asm lines A=A+1 repeated 'steps' times
   List<String> _advanceA(int steps) {
    final lines = <String>[];
    for (int i = 0; i < steps; i++) {
        lines.add('A=A+1'); // move to next cell in the segment
    }
    return lines;
    }

  /// Closes the output file.
  void close() {
    _output.close();
  }

  /// Writes multiple assembly lines to the output file.
  void _writeLines(List<String> lines) {
    for (final line in lines) {
      _output.writeln(line);
    }
  }

  /// Writes a comment line to the output ASM file.
  void _writeComment(String text) {
    _output.writeln('// $text');
  }

  String get arithmeticVmCommentPrefix => 'arithmetic';

  String get currentFileName => _currentFileName;
}