import 'dart:convert';

class MailAttachment {
  final String name;
  final String? mime;
  final int? size;
  final String? path;
  final String? url;

  const MailAttachment({
    required this.name,
    this.mime,
    this.size,
    this.path,
    this.url,
  });

  factory MailAttachment.fromJson(dynamic json) {
    if (json is Map<String, dynamic>) {
      final rawSize = json['size'];
      final parsedSize = rawSize is int
          ? rawSize
          : int.tryParse(rawSize?.toString() ?? '');
      return MailAttachment(
        name: (json['name'] ?? json['filename'] ?? 'Datei').toString(),
        mime: json['mime']?.toString(),
        size: parsedSize,
        path: json['path']?.toString(),
        url: json['url']?.toString(),
      );
    }
    return MailAttachment(name: json?.toString() ?? 'Datei');
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    if (mime != null) 'mime': mime,
    if (size != null) 'size': size,
    if (path != null) 'path': path,
    if (url != null) 'url': url,
  };

  String get formattedSize {
    final bytes = size;
    if (bytes == null || bytes < 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class EmailModel {
  final int id;
  final int? mailAccountId;
  final String sender;
  final String subject;
  final String body;
  final bool isRead;
  final String folder;
  final String? date;
  final List<MailAttachment> attachments;

  const EmailModel({
    required this.id,
    this.mailAccountId,
    required this.sender,
    required this.subject,
    required this.body,
    required this.isRead,
    required this.folder,
    this.date,
    this.attachments = const [],
  });

  static bool parseIsRead(dynamic value) {
    return value == true || value == 1 || value == '1' || value == 'true';
  }

  static String decodeMimeHeader(String input) {
    if (!input.contains('=?')) return input;
    // Join adjacent encoded-words separated only by whitespace per RFC 2047.
    final normalized = input.replaceAll(RegExp(r'\?=\s+=\?'), '?==?');
    final pattern = RegExp(
      r'=\?([^?]+)\?([QqBb])\?([^?]*)\?=',
      caseSensitive: false,
    );

    return normalized.replaceAllMapped(pattern, (match) {
      final charset = match.group(1)!.toLowerCase();
      final encoding = match.group(2)!.toUpperCase();
      final payload = match.group(3)!;

      try {
        List<int> bytes;
        if (encoding == 'B') {
          bytes = base64Decode(payload);
        } else {
          bytes = _decodeQuotedPrintableBytes(payload.replaceAll('_', ' '));
        }

        if (charset == 'utf-8' || charset == 'utf8') {
          return utf8.decode(bytes, allowMalformed: true);
        }
        return latin1.decode(bytes, allowInvalid: true);
      } catch (_) {
        return match.group(0)!;
      }
    });
  }

  static List<int> _decodeQuotedPrintableBytes(String input) {
    final bytes = <int>[];
    for (int i = 0; i < input.length; i++) {
      if (input[i] == '=' && i + 2 < input.length) {
        final hex = input.substring(i + 1, i + 3);
        final parsed = int.tryParse(hex, radix: 16);
        if (parsed != null) {
          bytes.add(parsed);
          i += 2;
          continue;
        }
      }
      bytes.add(input.codeUnitAt(i));
    }
    return bytes;
  }

  static String stripHtml(String htmlString) {
    final withoutStyleOrScript = htmlString.replaceAll(
      RegExp(
        r'<(style|script)[^>]*>[\s\S]*?</\1>',
        multiLine: true,
        caseSensitive: false,
      ),
      ' ',
    );
    final withBlockBreaks = withoutStyleOrScript.replaceAll(
      RegExp(
        r'</?(p|div|br|li|tr|h[1-6]|blockquote)[^>]*>',
        multiLine: true,
        caseSensitive: false,
      ),
      ' ',
    );
    final withoutTags = withBlockBreaks.replaceAll(
      RegExp(r'<[^>]*>', multiLine: true),
      '',
    );
    final decodedNumeric = withoutTags
        .replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
          final code = int.tryParse(m.group(1)!);
          if (code == null || code == 8203 || code == 8204 || code == 8205 || code == 65279) {
            return '';
          }
          return String.fromCharCode(code);
        })
        .replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
          final code = int.tryParse(m.group(1)!, radix: 16);
          if (code == null || code == 0x200B || code == 0x200C || code == 0x200D || code == 0xFEFF) {
            return '';
          }
          return String.fromCharCode(code);
        });
    return decodedNumeric
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll(RegExp(r'[\u200B-\u200D\uFEFF\u00AD]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  factory EmailModel.fromJson(Map<String, dynamic> json) {
    final rawAttachments = json['attachments'];
    List<dynamic> decodedAttachments = const [];
    if (rawAttachments is List) {
      decodedAttachments = rawAttachments;
    } else if (rawAttachments is String && rawAttachments.isNotEmpty) {
      try {
        final parsed = jsonDecode(rawAttachments);
        if (parsed is List) decodedAttachments = parsed;
      } catch (_) {}
    }

    final rawIsRead = json.containsKey('is_read')
        ? json['is_read']
        : json['isRead'];

    return EmailModel(
      id: (json['id'] is int)
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      mailAccountId: (json['mail_account_id'] is int)
          ? json['mail_account_id'] as int
          : int.tryParse(json['mail_account_id']?.toString() ?? ''),
      sender: decodeMimeHeader((json['sender'] ?? '').toString()),
      subject: decodeMimeHeader((json['subject'] ?? '(Kein Betreff)').toString()),
      body: (json['body'] ?? '').toString(),
      isRead: parseIsRead(rawIsRead),
      folder: (json['folder'] ?? 'inbox').toString(),
      date: json['date']?.toString(),
      attachments: decodedAttachments.map(MailAttachment.fromJson).toList(),
    );
  }

  Map<String, dynamic> toDbMap() {
    return {
      'id': id,
      'mail_account_id': mailAccountId,
      'sender': sender,
      'subject': subject,
      'body': body,
      'is_read': isRead ? 1 : 0,
      'folder': folder,
      'date': date,
      'attachments': jsonEncode(attachments.map((a) => a.toJson()).toList()),
    };
  }

  EmailModel copyWith({
    int? id,
    int? mailAccountId,
    String? sender,
    String? subject,
    String? body,
    bool? isRead,
    String? folder,
    String? date,
    List<MailAttachment>? attachments,
  }) {
    return EmailModel(
      id: id ?? this.id,
      mailAccountId: mailAccountId ?? this.mailAccountId,
      sender: sender ?? this.sender,
      subject: subject ?? this.subject,
      body: body ?? this.body,
      isRead: isRead ?? this.isRead,
      folder: folder ?? this.folder,
      date: date ?? this.date,
      attachments: attachments ?? this.attachments,
    );
  }

  String get senderName {
    final trimmed = sender.trim();
    if (trimmed.isEmpty) return 'Unbekannt';
    final name = trimmed.split('@').first.trim();
    return name.isEmpty ? trimmed : name;
  }

  String get senderInitial {
    final name = senderName.trim();
    return name.isEmpty ? '?' : name[0].toUpperCase();
  }

  String get plainTextPreview => stripHtml(body);

  DateTime? get parsedDate {
    if (date == null || date!.isEmpty) return null;
    return DateTime.tryParse(date!);
  }

  bool get isNewsletter {
    final lower = sender.toLowerCase();
    return lower.contains('newsletter') ||
        lower.contains('noreply') ||
        lower.contains('no-reply') ||
        lower.contains('marketing') ||
        lower.contains('info@') ||
        lower.contains('news@');
  }
}
