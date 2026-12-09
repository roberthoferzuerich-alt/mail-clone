import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mail_clone/models/email_model.dart';
import 'package:mail_clone/screens/login_screen.dart';
import 'package:mail_clone/widgets/email_detail_view.dart';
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

  testWidgets('EmailDetailView renders clickable attachments with preview and download', (
    WidgetTester tester,
  ) async {
    int? tappedIndex;
    bool? forcedDownload;
    final email = EmailModel(
      id: 99,
      sender: 'billing@example.com',
      subject: 'Ihre Rechnung',
      body: '<p>Anbei die Rechnung.</p>',
      isRead: true,
      folder: 'inbox',
      attachments: const [
        MailAttachment(
          name: 'Rechnung_2026.pdf',
          mime: 'application/pdf',
          size: 51200,
          path: 'attachments/99/0_Rechnung_2026.pdf',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmailDetailView(
            email: email,
            onArchive: () {},
            onDelete: () {},
            onMoveToFolder: (_) {},
            onAttachmentTap: (index, _, {bool forceDownload = false}) async {
              tappedIndex = index;
              forcedDownload = forceDownload;
            },
          ),
        ),
      ),
    );

    expect(find.text('1 Anhang'), findsOneWidget);
    expect(find.text('Rechnung_2026.pdf'), findsOneWidget);
    expect(find.text('50.0 KB'), findsOneWidget);

    await tester.tap(find.text('Rechnung_2026.pdf'));
    await tester.pumpAndSettle();
    expect(tappedIndex, 0);
    expect(forcedDownload, isFalse);

    await tester.tap(find.byTooltip('Herunterladen'));
    await tester.pumpAndSettle();
    expect(tappedIndex, 0);
    expect(forcedDownload, isTrue);
  });
}
