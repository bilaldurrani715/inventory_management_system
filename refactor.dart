// ignore_for_file: avoid_print
import 'dart:io';
import 'package:path/path.dart' as p;

void main() async {
  final libDir = Directory('lib');
  final libPath = libDir.absolute.path;

  if (!libDir.existsSync()) {
    print('lib directory not found');
    exit(1);
  }

  // 1. Collect all Dart files in lib
  List<File> allFiles = [];
  await for (var entity in libDir.list(recursive: true, followLinks: false)) {
    if (entity is File && entity.path.endsWith('.dart')) {
      allFiles.add(entity);
    }
  }

  print('Found ${allFiles.length} Dart files.');

  // 2. Define move rules. Returns the new relative path inside lib/
  String getNewRelativePath(String originalRelativePath) {
    String path = originalRelativePath.replaceAll('\\', '/');

    // Models
    if (path.startsWith('core/Models/')) {
      return path.replaceFirst('core/Models/', 'data/models/');
    }
    // Providers
    if (path.startsWith('core/Provider/')) {
      return path.replaceFirst('core/Provider/', 'providers/');
    }
    // Services in features
    if (path.startsWith('core/features/Services/')) {
      return path.replaceFirst('core/features/Services/', 'services/');
    }
    // Services in core
    if (path.startsWith('core/services/')) {
      return path.replaceFirst('core/services/', 'services/');
    }
    // DAOs in database
    if (path.startsWith('database/') && path.endsWith('_dao.dart')) {
      return path.replaceFirst('database/', 'data/daos/');
    }
    // Services in database
    if (path.startsWith('database/') && path.endsWith('_service.dart')) {
      return path.replaceFirst('database/', 'services/');
    }
    // DAOs in features
    if (path.contains('_dao.dart')) {
      String name = p.basename(path);
      return 'data/daos/$name';
    }

    // Database Helper
    if (path == 'database/database_helper.dart') {
      return 'data/database/database_helper.dart';
    }
    if (path == 'database/seed_data.dart') {
      return 'data/database/seed_data.dart';
    }

    // Widgets
    if (path.startsWith('core/widgets/dialogs/')) {
      return path.replaceFirst(
        'core/widgets/dialogs/',
        'presentation/widgets/dialogs/',
      );
    }
    if (path.startsWith('core/widgets/')) {
      return path.replaceFirst(
        'core/widgets/',
        'presentation/widgets/components/',
      );
    }

    // Screens in Features
    if (path.startsWith('core/features/')) {
      return path.replaceFirst('core/features/', 'presentation/screens/');
    }

    // Leave core/theme, core/routes, core/utils, core/domain alone
    return path;
  }

  // 3. Map out old paths to new paths
  Map<String, String> oldToNewAbsPaths = {};
  Map<String, String> oldToNewPackageImports = {};

  for (var file in allFiles) {
    String relativeToLib = p.relative(file.absolute.path, from: libPath);
    String newRelative = getNewRelativePath(relativeToLib);

    String oldAbs = p.normalize(file.absolute.path);
    String newAbs = p.normalize(p.join(libPath, newRelative));

    oldToNewAbsPaths[oldAbs] = newAbs;

    // Build the package import string e.g., package:inventory_management_system/data/models/...
    String packageImportPath = newRelative.replaceAll('\\', '/');
    oldToNewPackageImports[oldAbs] =
        'package:inventory_management_system/$packageImportPath';
  }

  // 4. Update file contents (Rewrite imports)
  // We read from the OLD file path, update its contents in memory.
  final RegExp importRegex = RegExp(r'''import\s+['"]([^'"]+)['"](.*);''');

  Map<String, String> modifiedContents = {};

  for (var file in allFiles) {
    String oldAbs = p.normalize(file.absolute.path);
    print('Processing \$oldAbs');
    String content = await file.readAsString();

    String newContent = content.replaceAllMapped(importRegex, (match) {
      String importedStr = match.group(1)!;
      String restOfLine = match.group(2)!;

      // Ignore dart:, package: (if it's external dependencies)
      if (importedStr.startsWith('dart:')) return match.group(0)!;

      // If it's an internal package import
      if (importedStr.startsWith('package:inventory_management_system/')) {
        // Resolve to old absolute, then map to new package import
        String internalRelative = importedStr.replaceFirst(
          'package:inventory_management_system/',
          '',
        );
        String absPath = p.normalize(p.join(libPath, internalRelative));
        if (oldToNewPackageImports.containsKey(absPath)) {
          return "import '${oldToNewPackageImports[absPath]}'$restOfLine;";
        }
        return match.group(0)!;
      }

      // If it's a package import for another library, ignore
      if (importedStr.startsWith('package:')) return match.group(0)!;

      // It is a relative import. Resolve it.
      String fileDirPath = p.dirname(oldAbs);
      String absImportedPath = p.normalize(p.join(fileDirPath, importedStr));

      // Check if it's one of files being moved
      if (oldToNewPackageImports.containsKey(absImportedPath)) {
        return "import '${oldToNewPackageImports[absImportedPath]}'$restOfLine;";
      }

      return match.group(0)!;
    });

    modifiedContents[oldAbs] = newContent;
  }

  // 5. Create new files and delete old ones
  for (var entry in oldToNewAbsPaths.entries) {
    String oldAbs = entry.key;
    String newAbs = entry.value;
    String newContent = modifiedContents[oldAbs]!;

    // Make sure directory exists
    File newFile = File(newAbs);
    if (!newFile.parent.existsSync()) {
      newFile.parent.createSync(recursive: true);
    }

    await newFile.writeAsString(newContent);

    // If old file is not the same as new file, delete old file
    if (oldAbs != newAbs) {
      File(oldAbs).deleteSync();
    }
  }

  print('Migration completed successfully.');
}
