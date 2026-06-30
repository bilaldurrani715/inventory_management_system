// ignore_for_file: avoid_print

import 'dart:io';

void main() async {
  // We can't use path_provider in a standalone dart script easily without flutter.
  // But we can check common locations.
  List<String> paths = [
    'C:/Users/durrani/Documents/inventory.db',
    'D:/RND projects/StudioProjects/inventory_management_system/inventory.db',
  ];

  for (var p in paths) {
    print('Checking $p: ${File(p).existsSync()}');
  }
}
