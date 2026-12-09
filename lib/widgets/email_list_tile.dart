import 'package:flutter/material.dart';
import '../models/email_model.dart';
import '../theme/app_theme.dart';
import '../utils/date_formatter.dart';

class EmailListTile extends StatelessWidget {
  final EmailModel email;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onArchive;
  final VoidCallback onDelete;

  const EmailListTile({
    super.key,
    required this.email,
    required this.isSelected,
    required this.onTap,
    required this.onArchive,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final subtleText = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    final cardColor = isSelected
        ? AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.08)
        : (isDark ? AppColors.darkSurface : AppColors.lightSurface);

    final borderColor = isSelected
        ? AppColors.primary.withValues(alpha: 0.6)
        : (isDark ? AppColors.darkBorder : AppColors.lightBorder);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Dismissible(
        key: ValueKey('mail-${email.id}'),
        direction: DismissDirection.horizontal,
        background: Container(
          decoration: BoxDecoration(
            color: AppColors.success,
            borderRadius: BorderRadius.circular(16),
          ),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.only(left: 22),
          child: const Row(
            children: [
              Icon(Icons.archive_rounded, color: Colors.white),
              SizedBox(width: 8),
              Text(
                'Archivieren',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        secondaryBackground: Container(
          decoration: BoxDecoration(
            color: AppColors.danger,
            borderRadius: BorderRadius.circular(16),
          ),
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 22),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                'Löschen',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(width: 8),
              Icon(Icons.delete_rounded, color: Colors.white),
            ],
          ),
        ),
        onDismissed: (direction) {
          if (direction == DismissDirection.startToEnd) {
            onArchive();
          } else {
            onDelete();
          }
        },
        child: Material(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: borderColor,
                  width: isSelected ? 1.4 : 1,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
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
                            fontSize: 17,
                          ),
                        ),
                      ),
                      if (!email.isRead)
                        Positioned(
                          right: -1,
                          top: -1,
                          child: Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isDark
                                    ? AppColors.darkSurface
                                    : AppColors.lightSurface,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                email.senderName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: email.isRead
                                      ? FontWeight.w500
                                      : FontWeight.w700,
                                  color: onSurface,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (email.attachments.isNotEmpty) ...[
                              Icon(
                                Icons.attach_file_rounded,
                                size: 15,
                                color: subtleText,
                              ),
                              const SizedBox(width: 4),
                            ],
                            Text(
                              formatEmailListDate(email.date),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: email.isRead
                                    ? FontWeight.w400
                                    : FontWeight.w700,
                                color: email.isRead
                                    ? subtleText
                                    : AppColors.primaryLight,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          email.subject,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: email.isRead
                                ? FontWeight.w400
                                : FontWeight.w600,
                            color: onSurface,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          email.plainTextPreview.isEmpty
                              ? '(Keine Vorschau)'
                              : email.plainTextPreview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, color: subtleText),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
