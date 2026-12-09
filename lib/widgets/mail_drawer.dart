import 'package:flutter/material.dart';
import '../features/releases/screens/release_screen.dart';
import '../models/mail_account.dart';
import '../screens/accounts_screen.dart';
import '../screens/settings_screen.dart';
import '../theme/app_theme.dart';

class MailDrawer extends StatelessWidget {
  final String currentFolder;
  final Map<String, int> unreadCounts;
  final List<MailAccount> accounts;
  final MailAccount? selectedAccount;
  final String? userName;
  final String? userEmail;
  final ValueChanged<MailAccount>? onAccountSelected;
  final ValueChanged<String> onFolderSelected;
  final VoidCallback? onComposePressed;
  final bool isPermanentSidebar;

  const MailDrawer({
    super.key,
    required this.currentFolder,
    required this.unreadCounts,
    this.accounts = const [],
    this.selectedAccount,
    this.userName,
    this.userEmail,
    this.onAccountSelected,
    required this.onFolderSelected,
    this.onComposePressed,
    this.isPermanentSidebar = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = _buildSidebarContent(context);
    if (isPermanentSidebar) {
      return content;
    }
    return Drawer(width: 300, child: content);
  }

  Widget _buildSidebarContent(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Container(
      decoration: BoxDecoration(
        color: surface,
        border: isPermanentSidebar
            ? Border(right: BorderSide(color: border))
            : null,
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Brand header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      gradient: AppColors.brandGradient,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.mail_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Aether Mail',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: onSurface,
                      ),
                    ),
                  ),
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: themeNotifier,
                    builder: (_, mode, _) {
                      final dark = mode == ThemeMode.dark;
                      return IconButton(
                        icon: Icon(
                          dark
                              ? Icons.light_mode_rounded
                              : Icons.dark_mode_rounded,
                          size: 20,
                        ),
                        tooltip: dark ? 'Heller Modus' : 'Dunkler Modus',
                        onPressed: () => setThemeMode(
                          dark ? ThemeMode.light : ThemeMode.dark,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            if (onComposePressed != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: AppColors.brandGradient,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.25),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ElevatedButton.icon(
                      onPressed: onComposePressed,
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      label: const Text(
                        'Neue Nachricht',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Account switcher bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ...accounts.map((acc) {
                            final isSelected = selectedAccount?.id == acc.id;
                            return Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: Tooltip(
                                message: acc.email,
                                child: GestureDetector(
                                  onTap: () {
                                    if (!isPermanentSidebar) {
                                      Navigator.pop(context);
                                    }
                                    onAccountSelected?.call(acc);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.all(2.5),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: isSelected
                                            ? AppColors.primary
                                            : Colors.transparent,
                                        width: 2.2,
                                      ),
                                    ),
                                    child: Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: acc.isGmail
                                            ? const LinearGradient(
                                                colors: [
                                                  Color(0xFFEF4444),
                                                  Color(0xFFF97316),
                                                ],
                                              )
                                            : AppColors.avatarGradientFor(
                                                acc.email,
                                              ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        acc.avatarInitial,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                          IconButton.outlined(
                            icon: const Icon(Icons.add_rounded, size: 18),
                            tooltip: 'Konten verwalten',
                            onPressed: () {
                              if (!isPermanentSidebar) {
                                Navigator.pop(context);
                              }
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const AccountsScreen(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (selectedAccount != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    selectedAccount!.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? Colors.grey.shade400
                          : Colors.grey.shade600,
                    ),
                  ),
                ),
              ),

            Divider(height: 1, color: border),

            // Folder list
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                children: [
                  _buildFolderTile(
                    context,
                    Icons.inbox_rounded,
                    'Posteingang',
                    'inbox',
                  ),
                  _buildFolderTile(
                    context,
                    Icons.send_rounded,
                    'Gesendet',
                    'sent',
                  ),
                  _buildFolderTile(
                    context,
                    Icons.drafts_outlined,
                    'Entwürfe',
                    'drafts',
                  ),
                  _buildFolderTile(
                    context,
                    Icons.archive_outlined,
                    'Archiv',
                    'archive',
                  ),
                  _buildFolderTile(
                    context,
                    Icons.report_gmailerrorred_outlined,
                    'Junk-E-Mail',
                    'junk',
                  ),
                  _buildFolderTile(
                    context,
                    Icons.delete_outline_rounded,
                    'Papierkorb',
                    'trash',
                  ),
                  const SizedBox(height: 8),
                  Divider(height: 1, color: border),
                  const SizedBox(height: 6),
                  ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    leading: const Icon(
                      Icons.new_releases_outlined,
                      size: 20,
                      color: AppColors.primaryLight,
                    ),
                    title: const Text(
                      'Releases & Neuerungen',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () {
                      if (!isPermanentSidebar) {
                        Navigator.pop(context);
                      }
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const ReleaseScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            Divider(height: 1, color: border),

            // User profile & Settings footer
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                    child: Text(
                      (userName != null && userName!.isNotEmpty)
                          ? userName![0].toUpperCase()
                          : 'U',
                      style: const TextStyle(
                        color: AppColors.primaryLight,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          userName ?? 'Mein Konto',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: onSurface,
                          ),
                        ),
                        if (userEmail != null)
                          Text(
                            userEmail!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark
                                  ? Colors.grey.shade400
                                  : Colors.grey.shade600,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings_outlined, size: 20),
                    tooltip: 'Einstellungen',
                    onPressed: () {
                      if (!isPermanentSidebar) {
                        Navigator.pop(context);
                      }
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const SettingsScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFolderTile(
    BuildContext context,
    IconData icon,
    String title,
    String folder,
  ) {
    final isSelected = currentFolder == folder;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final count = unreadCounts[folder] ?? 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: isSelected
            ? AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.1)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            if (!isPermanentSidebar) {
              Navigator.pop(context);
            }
            onFolderSelected(folder);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: isSelected
                      ? AppColors.primaryLight
                      : (isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected
                          ? AppColors.primaryLight
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                if (count > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      count.toString(),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? Colors.white
                            : AppColors.primaryLight,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
