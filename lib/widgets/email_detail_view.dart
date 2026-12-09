import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import '../models/email_model.dart';
import '../screens/compose_email_screen.dart';
import '../theme/app_theme.dart';
import '../utils/date_formatter.dart';

class EmailDetailView extends StatelessWidget {
  final EmailModel email;
  final int? accountId;
  final bool isBusy;
  final VoidCallback onArchive;
  final VoidCallback onDelete;
  final ValueChanged<String> onMoveToFolder;

  const EmailDetailView({
    super.key,
    required this.email,
    this.accountId,
    this.isBusy = false,
    required this.onArchive,
    required this.onDelete,
    required this.onMoveToFolder,
  });

  void _openCompose(BuildContext context, {required bool forward}) {
    final originalSubject = email.subject;
    final subject = forward
        ? 'WG: $originalSubject'
        : (originalSubject.startsWith('AW:')
              ? originalSubject
              : 'AW: $originalSubject');

    final date = formatEmailDateTime(email.date);
    final plainTextBody = EmailModel.stripHtml(email.body);
    final quotedLines = plainTextBody.replaceAll('\n', '\n> ');
    final quotedBody =
        '\n\n\n--- Ursprüngliche Nachricht ---\n'
        'Von: ${email.sender}\n'
        'Datum: $date\n'
        'Betreff: $originalSubject\n\n'
        '> $quotedLines';

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ComposeEmailScreen(
          accountId: accountId,
          initialTo: forward ? '' : email.sender,
          initialSubject: subject,
          initialBody: quotedBody,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Column(
      children: [
        // Action toolbar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: surface,
            border: Border(bottom: BorderSide(color: border)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  email.folder.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryLight,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const Spacer(),
              IconButton.filledTonal(
                icon: const Icon(Icons.archive_outlined, size: 20),
                tooltip: 'Archivieren',
                onPressed: isBusy ? null : onArchive,
              ),
              const SizedBox(width: 6),
              PopupMenuButton<String>(
                tooltip: 'In Ordner verschieben',
                enabled: !isBusy,
                onSelected: onMoveToFolder,
                icon: const Icon(Icons.drive_file_move_outlined, size: 20),
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'inbox', child: Text('Posteingang')),
                  PopupMenuItem(value: 'archive', child: Text('Archiv')),
                  PopupMenuItem(value: 'junk', child: Text('Junk-E-Mail')),
                  PopupMenuItem(value: 'trash', child: Text('Papierkorb')),
                ],
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: AppColors.danger,
                ),
                tooltip: 'Löschen',
                onPressed: isBusy ? null : onDelete,
              ),
            ],
          ),
        ),
        // Email body
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  email.subject,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: onSurface,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: AppColors.avatarGradientFor(email.sender),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          email.senderInitial,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              email.senderName,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              email.sender,
                              style: TextStyle(
                                color: isDark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade600,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        formatEmailDateTime(email.date),
                        style: TextStyle(
                          color: isDark
                              ? Colors.grey.shade400
                              : Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (email.attachments.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: email.attachments.map((att) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.insert_drive_file_outlined,
                              size: 16,
                              color: AppColors.primaryLight,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              att.name,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border),
                  ),
                  child: HtmlWidget(
                    email.body.isEmpty ? '<p>(Kein Inhalt)</p>' : email.body,
                    textStyle: TextStyle(
                      fontSize: 15.5,
                      color: onSurface,
                      height: 1.6,
                    ),
                    customStylesBuilder: (element) {
                      if (element.localName == 'a') {
                        return {'color': '#4F46E5'};
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        // Bottom quick reply bar
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: surface,
              border: Border(top: BorderSide(color: border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _openCompose(context, forward: false),
                    icon: const Icon(Icons.reply_rounded, size: 18),
                    label: const Text('Antworten'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _openCompose(context, forward: true),
                    icon: const Icon(Icons.forward_rounded, size: 18),
                    label: const Text('Weiterleiten'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
