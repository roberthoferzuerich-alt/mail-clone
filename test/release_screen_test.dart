import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mail_clone/features/releases/screens/release_screen.dart';

void main() {
  test('assets/md/releases.json parses cleanly and matches pubspec version', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull);
    final pubspecVersion = match!.group(1)!;

    final raw = File('assets/md/releases.json').readAsStringSync();
    final decoded = jsonDecode(raw) as List<dynamic>;
    expect(decoded, isNotEmpty);

    final entries = decoded
        .whereType<Map<String, dynamic>>()
        .map(ReleaseEntry.fromJson)
        .toList();
    expect(entries.first.version, pubspecVersion);
    expect(entries.first.changes, isNotEmpty);
  });

  testWidgets('ReleaseScreen renders title, Aktuell badge, and current version', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ReleaseScreen(
          loader: () async => const [
            ReleaseEntry(
              version: '1.0.0',
              date: '2026-12-09',
              title: 'Aether Mail – Erstes Release',
              summary: 'Zusammenfassung',
              changes: [
                ReleaseChange(type: 'feature', text: 'Neues Design'),
                ReleaseChange(type: 'fix', text: 'Fehler behoben'),
              ],
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Releases & Neuerungen'), findsOneWidget);
    expect(find.text('Aktuell'), findsOneWidget);
    expect(find.text('v1.0.0'), findsWidgets);
    expect(find.text('Aether Mail – Erstes Release'), findsOneWidget);
  });
}
