import 'dart:io';

void main() {
  var diff = File('extracted_diff.txt').readAsStringSync();
  var lines = diff.split('\n');
  var methodLines = <String>[];
  bool inMethod = false;

  for (var line in lines) {
    if (line.startsWith('+  static Future<void> generateSufyanInvoicePdf')) {
      inMethod = true;
    }
    if (inMethod) {
      if (line.startsWith('+')) {
        methodLines.add(line.substring(1));
      } else if (line.startsWith(' ')) {
        // if it's the start of the next method, break
        if (line.contains('static Future<void> generateHassanInvoicePdf')) {
          break;
        }
        methodLines.add(line.substring(1));
      } else if (line.isEmpty) {
        methodLines.add('');
      }
    }
  }

  // Just to be sure we remove trailing context lines that might have been added
  while (methodLines.isNotEmpty && !methodLines.last.trim().endsWith('}')) {
    methodLines.removeLast();
  }

  File('restored_method.dart').writeAsStringSync(methodLines.join('\n'));
}
