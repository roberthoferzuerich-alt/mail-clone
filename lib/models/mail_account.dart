class MailAccount {
  final int id;
  final String email;
  final String imapHost;
  final int imapPort;
  final String smtpHost;
  final int smtpPort;

  const MailAccount({
    required this.id,
    required this.email,
    this.imapHost = '',
    this.imapPort = 993,
    this.smtpHost = '',
    this.smtpPort = 587,
  });

  factory MailAccount.fromJson(Map<String, dynamic> json) {
    return MailAccount(
      id: (json['id'] is int)
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      email: (json['email'] ?? '').toString(),
      imapHost: (json['imap_host'] ?? '').toString(),
      imapPort: (json['imap_port'] is int)
          ? json['imap_port'] as int
          : int.tryParse(json['imap_port']?.toString() ?? '') ?? 993,
      smtpHost: (json['smtp_host'] ?? '').toString(),
      smtpPort: (json['smtp_port'] is int)
          ? json['smtp_port'] as int
          : int.tryParse(json['smtp_port']?.toString() ?? '') ?? 587,
    );
  }

  bool get isGmail => email.toLowerCase().contains('gmail');

  String get avatarInitial {
    if (isGmail) return 'G';
    final trimmed = email.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split('@');
    final domain = parts.length > 1 ? parts.last.trim() : '';
    if (domain.isNotEmpty) return domain[0].toUpperCase();
    return trimmed[0].toUpperCase();
  }
}
