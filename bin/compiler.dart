import 'dart:io';
import 'package:compiler/vm_to_asm_translator.dart';

void main(List<String> arguments) {
  stdout.write('Enter input directory path: ');
  String? inputPath = stdin.readLineSync();

  if (inputPath == null || inputPath.trim().isEmpty) {
    print('No path was entered.');
    return;
  }

  inputPath = inputPath.trim();

  try {
    final translator = VmToAsmTranslator();
    translator.translateDirectory(inputPath);
  } catch (e) {
    print('Error: $e');
  }
}