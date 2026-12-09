import 'package:flutter_test/flutter_test.dart';
import 'package:mail_clone/models/email_model.dart';
import 'package:mail_clone/models/mail_account.dart';

void main() {
  group('EmailModel', () {
    test('normalizes is_read and isRead across bool, int, and string', () {
      expect(EmailModel.fromJson({'id': 1, 'is_read': 1}).isRead, isTrue);
      expect(EmailModel.fromJson({'id': 2, 'is_read': '1'}).isRead, isTrue);
      expect(EmailModel.fromJson({'id': 3, 'isRead': true}).isRead, isTrue);
      expect(EmailModel.fromJson({'id': 4, 'is_read': 0}).isRead, isFalse);
      expect(EmailModel.fromJson({'id': 5}).isRead, isFalse);
    });

    test('handles empty or null sender safely without RangeError', () {
      final email = EmailModel.fromJson({'id': 10, 'sender': ''});
      expect(email.senderName, 'Unbekannt');
      expect(email.senderInitial, 'U');
      expect(email.subject, '(Kein Betreff)');
    });

    test('strips HTML tags, style blocks, and zero-width entities cleanly', () {
      final email = EmailModel.fromJson({
        'id': 11,
        'body':
            '<style>body{color:red}</style><p>&#8203; Hallo&nbsp;<b>Welt</b> &amp; Freunde!&#x200B;</p>',
      });
      expect(email.plainTextPreview, 'Hallo Welt & Freunde!');
    });

    test('decodes MIME Q and B encoded subjects cleanly', () {
      final utf8Q = EmailModel.fromJson({
        'id': 14,
        'subject': '=?UTF-8?Q?Bestellbest=C3=A4tigung?=',
      });
      final win1252Q = EmailModel.fromJson({
        'id': 15,
        'subject': '=?Windows-1252?Q?Re:_Ihre_Bestellung_bei_Manor?=',
      });
      final utf8B = EmailModel.fromJson({
        'id': 16,
        'subject': '=?UTF-8?B?VGVzdCBGw7xyIE1haWw=?=',
      });
      expect(utf8Q.subject, 'Bestellbestätigung');
      expect(win1252Q.subject, 'Re: Ihre Bestellung bei Manor');
      expect(utf8B.subject, 'Test Für Mail');
    });

    test('parses attachment metadata and formats file sizes', () {
      final email = EmailModel.fromJson({
        'id': 17,
        'attachments': [
          {
            'name': 'rechnung.pdf',
            'mime': 'application/pdf',
            'size': 204800,
            'path': 'attachments/17/0_rechnung.pdf',
          },
          {
            'name': 'foto.jpg',
            'mime': 'image/jpeg',
            'size': 2097152,
          },
        ],
      });
      expect(email.attachments.length, 2);
      expect(email.attachments[0].name, 'rechnung.pdf');
      expect(email.attachments[0].mime, 'application/pdf');
      expect(email.attachments[0].formattedSize, '200.0 KB');
      expect(email.attachments[1].formattedSize, '2.0 MB');
    });

    test('detects newsletter senders correctly', () {
      final newsletter = EmailModel.fromJson({
        'id': 12,
        'sender': 'noreply@shop.example',
      });
      final personal = EmailModel.fromJson({
        'id': 13,
        'sender': 'anna@example.com',
      });
      expect(newsletter.isNewsletter, isTrue);
      expect(personal.isNewsletter, isFalse);
    });
  });

  group('MailAccount', () {
    test('extracts avatar initial safely for Gmail and IMAP accounts', () {
      final gmail = MailAccount.fromJson({
        'id': 1,
        'email': 'max@gmail.com',
      });
      final imap = MailAccount.fromJson({
        'id': 2,
        'email': 'max@proton.me',
      });
      final broken = MailAccount.fromJson({'id': 3, 'email': 'invalid@'});

      expect(gmail.isGmail, isTrue);
      expect(gmail.avatarInitial, 'G');
      expect(imap.isGmail, isFalse);
      expect(imap.avatarInitial, 'P');
      expect(broken.avatarInitial, 'I');
    });
  });
}
