import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mail_clone/models/email_model.dart';
import 'package:mail_clone/screens/login_screen.dart';
import 'package:mail_clone/widgets/email_list_tile.dart';

void main() {
  testWidgets(
    'LoginScreen renders empty fields, validates empty submit, and toggles server URL',
    (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

      expect(find.text('Willkommen bei Mail'), findsOneWidget);
      expect(find.text('test@example.com'), findsNothing);

      await tester.tap(find.text('Anmelden'));
      await tester.pump();

      expect(
        find.text('Bitte E-Mail-Adresse und Passwort eingeben.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Server-URL'));
      await tester.pump();

      expect(find.text('Laragon (.test)'), findsOneWidget);
      expect(find.text('Localhost :8000'), findsOneWidget);
    },
  );

  testWidgets('EmailListTile renders sender, subject, and clean preview', (
    WidgetTester tester,
  ) async {
    final email = EmailModel(
      id: 42,
      sender: 'anna@example.com',
      subject: 'Projekt-Update',
      body: '<p>Hallo <b>Team</b>, alles bereit!</p>',
      isRead: false,
      folder: 'inbox',
      date: DateTime.now().toIso8601String(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmailListTile(
            email: email,
            isSelected: true,
            onTap: () {},
            onArchive: () {},
            onDelete: () {},
          ),
        ),
      ),
    );

    expect(find.text('anna'), findsOneWidget);
    expect(find.text('Projekt-Update'), findsOneWidget);
    expect(find.text('Hallo Team, alles bereit!'), findsOneWidget);
  });
}
