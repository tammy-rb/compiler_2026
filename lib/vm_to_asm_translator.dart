import 'dart:io';

import 'package:compiler/code_writer.dart';
import 'package:compiler/command_type.dart';
import 'package:compiler/parser.dart';

/// VM to ASM Translator
///
/// Responsible for translating all .vm files in a directory
/// into a single .asm output file.
class VmToAsmTranslator {
  void translateDirectory(String inputDirectoryPath) {
    final inputDirectory = Directory(inputDirectoryPath);

    if (!inputDirectory.existsSync()) {
      throw Exception('The directory does not exist: $inputDirectoryPath');
    }

    final directoryName = _getDirectoryName(inputDirectoryPath);
    final outputAsmPath =
        '$inputDirectoryPath${Platform.pathSeparator}$directoryName.asm';

    final vmFiles = _getVmFiles(inputDirectory);

    if (vmFiles.isEmpty) {
      throw Exception('No .vm files were found in: $inputDirectoryPath');
    }

    final writer = CodeWriter(outputAsmPath);

    for (final vmFile in vmFiles) {
      final fileName = _getFileNameWithoutExtension(vmFile.path, 'vm');

      writer.setFileName(fileName);

      final parser = Parser(vmFile.path);

      while (parser.hasMoreCommands()) {
        parser.advance();

        final type = parser.commandType();

        if (type == CommandType.arithmetic) {
          writer.writeArithmetic(parser.arg1());
        } else if (type == CommandType.push || type == CommandType.pop) {
          writer.writePushPop(type, parser.arg1(), parser.arg2());
        }
      }

      print('Finished translating: ${vmFile.path}');
    }

    writer.close();
    print('Output file is ready: $outputAsmPath');
  }

  List<File> _getVmFiles(Directory directory) {
    final allEntities = directory.listSync();
    final vmFiles = <File>[];

    for (final entity in allEntities) {
      if (entity is File && entity.path.toLowerCase().endsWith('.vm')) {
        vmFiles.add(entity);
      }
    }

    return vmFiles;
  }

  String _getDirectoryName(String path) {
    final parts = path.split(RegExp(r'[\\/]'));
    final cleaned = parts.where((p) => p.isNotEmpty).toList();
    return cleaned.last;
  }

  String _getFileNameWithoutExtension(String filePath, String extension) {
    final fileName = filePath.split(RegExp(r'[\\/]')).last;
    return fileName.substring(0, fileName.length - (extension.length + 1));
  }
}