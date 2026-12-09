import 'dart:convert';
import 'dart:io';

const Set<String> _allowedChangeTypes = {'feature', 'improvement', 'fix'};

void main(List<String> args) {
  String? tagArg;
  for (int i = 0; i < args.length; i++) {
    if (args[i] == '--tag' && i + 1 < args.length) {
      tagArg = args[i + 1];
      break;
    }
  }
  tagArg ??= Platform.environment['GITHUB_REF_NAME'];

  var hasErrors = false;

  void ok(String msg) => stdout.writeln('[OK] $msg');
  void fail(String msg) {
    stderr.writeln('[FEHLER] $msg');
    hasErrors = true;
  }

  // 1. Check pubspec.yaml version
  final pubspecFile = File('pubspec.yaml');
  if (!pubspecFile.existsSync()) {
    fail('pubspec.yaml nicht gefunden.');
    exit(1);
  }
  final pubspecContent = pubspecFile.readAsStringSync();
  final versionMatch = RegExp(
    r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+(?:\+[0-9]+)?)\s*$',
    multiLine: true,
  ).firstMatch(pubspecContent);

  if (versionMatch == null) {
    fail('Keine gültige Semver-Version in pubspec.yaml gefunden.');
    exit(1);
  }

  final fullVersion = versionMatch.group(1)!;
  final semver = fullVersion.split('+').first;
  ok('pubspec.yaml Version: $fullVersion (Semver: $semver)');

  // 2. Check Git tag if provided
  if (tagArg != null && tagArg.startsWith('v')) {
    final expectedTag = 'v$semver';
    if (tagArg != expectedTag) {
      fail('Tag "$tagArg" stimmt nicht mit pubspec.yaml "$expectedTag" überein.');
    } else {
      ok('Git-Tag "$tagArg" stimmt mit pubspec.yaml überein.');
    }
  }

  // 3. Check assets/md/releases.json
  final releasesFile = File('assets/md/releases.json');
  if (!releasesFile.existsSync()) {
    fail('assets/md/releases.json nicht gefunden.');
  } else {
    try {
      final decoded = jsonDecode(releasesFile.readAsStringSync());
      if (decoded is! List || decoded.isEmpty) {
        fail('assets/md/releases.json muss ein nicht-leeres JSON-Array sein.');
      } else {
        final seenVersions = <String>{};
        for (int idx = 0; idx < decoded.length; idx++) {
          final entry = decoded[idx];
          if (entry is! Map<String, dynamic>) {
            fail('Eintrag #$idx in releases.json ist kein Objekt.');
            continue;
          }
          final v = entry['version']?.toString() ?? '';
          final d = entry['date']?.toString() ?? '';
          final t = entry['title']?.toString() ?? '';
          final s = entry['summary']?.toString() ?? '';
          final changes = entry['changes'];

          if (v.isEmpty || d.isEmpty || t.isEmpty || s.isEmpty) {
            fail('Eintrag #$idx in releases.json hat fehlende Pflichtfelder.');
          }
          if (!seenVersions.add(v)) {
            fail('Doppelte Version "$v" in assets/md/releases.json.');
          }
          if (idx == 0 && v != semver) {
            fail(
              'Neuester Eintrag in releases.json ("$v") stimmt nicht mit pubspec.yaml ("$semver") überein.',
            );
          }
          if (changes is! List || changes.isEmpty) {
            fail('Eintrag "$v" in releases.json hat keine changes.');
          } else {
            for (final change in changes) {
              if (change is! Map<String, dynamic>) {
                fail('Ungültiger change-Eintrag in Version "$v".');
                continue;
              }
              final type = change['type']?.toString() ?? '';
              final text = change['text']?.toString() ?? '';
              if (!_allowedChangeTypes.contains(type) || text.isEmpty) {
                fail('Ungültiger change-Typ "$type" oder leerer Text in "$v".');
              }
            }
          }
        }
        if (!hasErrors) {
          ok(
            'assets/md/releases.json gültig (${decoded.length} Release(s), aktuell: $semver).',
          );
        }
      }
    } catch (e) {
      fail('assets/md/releases.json enthält ungültiges JSON: $e');
    }
  }

  // 4. Check RELEASE_NOTES.md
  final notesFile = File('RELEASE_NOTES.md');
  if (!notesFile.existsSync()) {
    fail('RELEASE_NOTES.md nicht gefunden.');
  } else {
    final notesContent = notesFile.readAsStringSync().trim();
    if (notesContent.isEmpty) {
      fail('RELEASE_NOTES.md ist leer.');
    } else if (!notesContent.contains(semver)) {
      fail('RELEASE_NOTES.md erwähnt die aktuelle Version "$semver" nicht.');
    } else {
      ok('RELEASE_NOTES.md vorhanden und enthält Version $semver.');
    }
  }

  if (hasErrors) {
    exit(1);
  }
  ok('Alle Release-Prüfungen erfolgreich bestanden.');
}
