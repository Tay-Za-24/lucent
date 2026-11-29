import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lib uses no Material icons or buttons', () {
    final banned = RegExp(
      r'\bIcons\.|\b(FilledButton|TextButton|OutlinedButton|IconButton|SegmentedButton|'
      r'FloatingActionButton|NavigationBar|RadioListTile|SwitchListTile|ChoiceChip|'
      r'ActionChip|AlertDialog)\b',
    );
    final hits = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (banned.hasMatch(lines[i])) hits.add('${f.path}:${i + 1}: ${lines[i].trim()}');
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });
}
