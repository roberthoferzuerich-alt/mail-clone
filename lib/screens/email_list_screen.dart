import 'dart:async';
import 'package:flutter/material.dart';
import '../models/email_model.dart';
import '../models/mail_account.dart';
import '../services/api_service.dart';
import '../services/database_service.dart';
import '../theme/app_theme.dart';
import '../utils/date_formatter.dart';
import '../widgets/email_detail_view.dart';
import '../widgets/email_list_tile.dart';
import '../widgets/mail_drawer.dart';
import 'compose_email_screen.dart';
import 'email_detail_screen.dart';

class EmailListScreen extends StatefulWidget {
  const EmailListScreen({super.key});

  @override
  State<EmailListScreen> createState() => _EmailListScreenState();
}

class _EmailListScreenState extends State<EmailListScreen> {
  final ApiService _apiService = ApiService();
  final DatabaseService _databaseService = DatabaseService();
  final TextEditingController _searchController = TextEditingController();

  bool showRelevant = true;
  String currentFilter = 'Alle';
  List<EmailModel> emails = [];
  bool isLoading = true;
  bool isSyncing = false;
  bool isDetailBusy = false;
  String currentFolder = 'inbox';
  String searchQuery = '';

  Map<String, int> unreadCounts = {};
  List<MailAccount> accounts = [];
  MailAccount? selectedAccount;
  EmailModel? selectedEmail;
  String? userName;
  String? userEmail;
  Timer? _autoSyncTimer;
  double _sidebarWidth = 256;
  double _inboxWidth = 430;
  bool _isInboxCollapsed = false;

  static const Map<String, String> _folderTitles = {
    'inbox': 'Posteingang',
    'sent': 'Gesendet',
    'drafts': 'Entwürfe',
    'archive': 'Archiv',
    'junk': 'Junk-E-Mail',
    'trash': 'Papierkorb',
  };

  @override
  void initState() {
    super.initState();
    _loadInitialData();
    _autoSyncTimer = Timer.periodic(
      const Duration(seconds: 60),
      (_) => _backgroundSync(),
    );
  }

  @override
  void dispose() {
    _autoSyncTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _backgroundSync() async {
    if (!mounted || isSyncing || searchQuery.isNotEmpty) return;
    if (currentFolder != 'inbox' || selectedAccount == null) return;
    try {
      await _apiService.syncImap(accountId: selectedAccount!.id);
      if (!mounted) return;
      await Future.wait([fetchEmails(), fetchFolderCounts()]);
    } catch (_) {
      // Ignore transient network errors during background polling.
    }
  }

  Future<void> _loadUser() async {
    try {
      final user = await _apiService.fetchUser();
      if (!mounted || user == null) return;
      setState(() {
        userName = user['name']?.toString();
        userEmail = user['email']?.toString();
      });
    } catch (_) {}
  }

  Future<void> _loadAccounts({bool preserveSelection = true}) async {
    try {
      final fetched = await _apiService.fetchAccounts();
      if (!mounted) return;
      setState(() {
        accounts = fetched;
        if (fetched.isEmpty) {
          selectedAccount = null;
        } else if (preserveSelection && selectedAccount != null) {
          selectedAccount = fetched.firstWhere(
            (a) => a.id == selectedAccount!.id,
            orElse: () => fetched.first,
          );
        } else {
          selectedAccount = fetched.first;
        }
      });
    } catch (_) {
      // Keep existing accounts if offline.
    }
  }

  Future<void> _loadInitialData() async {
    await Future.wait([
      _loadUser(),
      _loadAccounts(preserveSelection: false),
    ]);
    if (!mounted) return;
    await Future.wait([fetchEmails(), fetchFolderCounts()]);
  }

  Future<void> fetchFolderCounts() async {
    try {
      final counts = await _apiService.fetchFolderCounts(
        accountId: selectedAccount?.id,
      );
      if (!mounted) return;
      setState(() {
        unreadCounts = counts;
      });
    } catch (_) {}
  }

  Future<void> fetchEmails() async {
    if (selectedAccount != null && searchQuery.isEmpty) {
      final localEmails = await _databaseService.getEmails(
        selectedAccount!.id,
        currentFolder,
      );
      if (!mounted) return;
      if (localEmails.isNotEmpty) {
        setState(() {
          emails = localEmails;
          isLoading = false;
        });
      } else {
        setState(() => isLoading = true);
      }
    } else if (mounted) {
      setState(() => isLoading = true);
    }

    try {
      final serverEmails = await _apiService.fetchEmails(
        folder: currentFolder,
        search: searchQuery,
        accountId: selectedAccount?.id,
      );

      if (selectedAccount != null && searchQuery.isEmpty) {
        await _databaseService.saveEmails(serverEmails);
      }

      if (!mounted) return;
      setState(() {
        emails = serverEmails;
        isLoading = false;
        if (selectedEmail != null) {
          final stillPresent = serverEmails.where(
            (e) => e.id == selectedEmail!.id,
          );
          selectedEmail = stillPresent.isNotEmpty ? stillPresent.first : null;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  Future<void> _refreshEmails() async {
    if (isSyncing) return;
    setState(() => isSyncing = true);
    try {
      await _loadAccounts(preserveSelection: true);
      String? syncMessage;
      String? syncError;
      if (currentFolder == 'inbox' && selectedAccount != null) {
        try {
          syncMessage = await _apiService.syncImap(
            accountId: selectedAccount!.id,
          );
        } catch (e) {
          syncError = e.toString().replaceFirst('Exception: ', '');
        }
      }
      if (!mounted) return;
      await Future.wait([fetchEmails(), fetchFolderCounts()]);
      if (mounted) {
        final feedback = syncError ?? syncMessage;
        if (feedback != null && feedback.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                feedback,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              backgroundColor: syncError != null ? AppColors.danger : null,
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: syncError != null ? 5 : 2),
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => isSyncing = false);
    }
  }

  Future<void> _deleteEmail(EmailModel email) async {
    final originalIndex = emails.indexWhere((e) => e.id == email.id);
    if (originalIndex == -1) return;

    setState(() {
      emails.removeAt(originalIndex);
      if (selectedEmail?.id == email.id) selectedEmail = null;
      isDetailBusy = true;
    });
    await _databaseService.deleteEmail(email.id);

    try {
      await _apiService.deleteEmail(email.id);
      fetchFolderCounts();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('E-Mail gelöscht'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        final insertIndex = originalIndex.clamp(0, emails.length);
        emails.insert(insertIndex, email);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Fehler beim Löschen: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => isDetailBusy = false);
    }
  }

  Future<void> _moveEmail(EmailModel email, String targetFolder) async {
    if (targetFolder == currentFolder) return;
    final originalIndex = emails.indexWhere((e) => e.id == email.id);
    if (originalIndex == -1) return;

    setState(() {
      emails.removeAt(originalIndex);
      if (selectedEmail?.id == email.id) selectedEmail = null;
      isDetailBusy = true;
    });
    await _databaseService.moveEmail(email.id, targetFolder);

    try {
      await _apiService.moveEmail(email.id, targetFolder);
      fetchFolderCounts();
      if (mounted) {
        final folderName = _folderTitles[targetFolder] ?? targetFolder;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Verschoben nach $folderName'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      await _databaseService.moveEmail(email.id, currentFolder);
      if (!mounted) return;
      setState(() {
        final insertIndex = originalIndex.clamp(0, emails.length);
        emails.insert(insertIndex, email);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Fehler beim Verschieben: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => isDetailBusy = false);
    }
  }

  Future<void> _markAsRead(EmailModel email) async {
    if (email.isRead) return;
    final originalIndex = emails.indexWhere((e) => e.id == email.id);
    if (originalIndex == -1) return;

    final updated = email.copyWith(isRead: true);
    setState(() {
      emails[originalIndex] = updated;
      if (selectedEmail?.id == email.id) {
        selectedEmail = updated;
      }
    });
    await _databaseService.updateReadStatus(email.id, true);

    try {
      await _apiService.markAsRead(email.id);
      fetchFolderCounts();
    } catch (_) {}
  }

  Future<void> _openCompose() async {
    final sent = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) =>
            ComposeEmailScreen(accountId: selectedAccount?.id),
      ),
    );
    if (sent == true && mounted) {
      fetchEmails();
      fetchFolderCounts();
    }
  }

  List<EmailModel> get displayedEmails {
    return emails.where((email) {
      if (currentFolder == 'inbox') {
        final matchesTabs = showRelevant
            ? !email.isNewsletter
            : email.isNewsletter;
        if (!matchesTabs) return false;
      }

      if (currentFilter == 'Ungelesen' && email.isRead) return false;
      if (currentFilter == 'Anhänge' && email.attachments.isEmpty) return false;
      return true;
    }).toList();
  }

  List<Object> _buildGroupedItems(List<EmailModel> list) {
    final items = <Object>[];
    String? lastGroup;
    for (final email in list) {
      final group = dateGroupLabel(email.parsedDate);
      if (group != lastGroup) {
        items.add(group);
        lastGroup = group;
      }
      items.add(email);
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

        if (isWide) {
          final maxSidebar = (constraints.maxWidth * 0.3).clamp(220.0, 360.0);
          final effectiveSidebar = _sidebarWidth.clamp(200.0, maxSidebar);
          final maxInbox = (constraints.maxWidth - effectiveSidebar - 320.0)
              .clamp(280.0, 720.0);
          final effectiveInbox = _inboxWidth.clamp(280.0, maxInbox);

          return Scaffold(
            body: Row(
              children: [
                SizedBox(
                  width: effectiveSidebar,
                  child: MailDrawer(
                    currentFolder: currentFolder,
                    unreadCounts: unreadCounts,
                    accounts: accounts,
                    selectedAccount: selectedAccount,
                    userName: userName,
                    userEmail: userEmail,
                    isPermanentSidebar: true,
                    onComposePressed: _openCompose,
                    onAccountSelected: _handleAccountSwitch,
                    onFolderSelected: _handleFolderSwitch,
                  ),
                ),
                _PaneResizer(
                  borderColor: border,
                  onDrag: (delta) {
                    setState(() {
                      _sidebarWidth = (_sidebarWidth + delta).clamp(
                        200.0,
                        maxSidebar,
                      );
                    });
                  },
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeInOut,
                  width: _isInboxCollapsed ? 0 : effectiveInbox,
                  clipBehavior: Clip.hardEdge,
                  decoration: const BoxDecoration(),
                  child: _isInboxCollapsed
                      ? const SizedBox.shrink()
                      : OverflowBox(
                          alignment: Alignment.topLeft,
                          minWidth: effectiveInbox,
                          maxWidth: effectiveInbox,
                          child: _buildMailFeedColumn(isWide: true),
                        ),
                ),
                if (!_isInboxCollapsed)
                  _PaneResizer(
                    borderColor: border,
                    onDrag: (delta) {
                      setState(() {
                        final next = _inboxWidth + delta;
                        if (next < 220.0) {
                          _isInboxCollapsed = true;
                        } else {
                          _inboxWidth = next.clamp(280.0, maxInbox);
                        }
                      });
                    },
                  ),
                Expanded(
                  child: Stack(
                    children: [
                      _buildReadingPane(),
                      if (_isInboxCollapsed)
                        Positioned(
                          left: 12,
                          top: 12,
                          child: FilledButton.tonalIcon(
                            onPressed: () {
                              setState(() => _isInboxCollapsed = false);
                            },
                            icon: const Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                            ),
                            label: Text(
                              _folderTitles[currentFolder] ?? 'Posteingang',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          drawer: MailDrawer(
            currentFolder: currentFolder,
            unreadCounts: unreadCounts,
            accounts: accounts,
            selectedAccount: selectedAccount,
            userName: userName,
            userEmail: userEmail,
            onAccountSelected: _handleAccountSwitch,
            onFolderSelected: _handleFolderSwitch,
          ),
          floatingActionButton: DecoratedBox(
            decoration: BoxDecoration(
              gradient: AppColors.brandGradient,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.35),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: FloatingActionButton.extended(
              onPressed: _openCompose,
              backgroundColor: Colors.transparent,
              foregroundColor: Colors.white,
              elevation: 0,
              icon: const Icon(Icons.edit_rounded),
              label: const Text(
                'Verfassen',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          body: SafeArea(child: _buildMailFeedColumn(isWide: false)),
        );
      },
    );
  }

  void _handleAccountSwitch(MailAccount acc) {
    setState(() {
      selectedAccount = acc;
      currentFolder = 'inbox';
      selectedEmail = null;
    });
    fetchEmails();
    fetchFolderCounts();
  }

  void _handleFolderSwitch(String folder) {
    setState(() {
      currentFolder = folder;
      searchQuery = '';
      selectedEmail = null;
      _searchController.clear();
    });
    fetchEmails();
  }

  Widget _buildMailFeedColumn({required bool isWide}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final visibleEmails = displayedEmails;
    final groupedItems = _buildGroupedItems(visibleEmails);
    final folderTitle = _folderTitles[currentFolder] ?? currentFolder;

    return Column(
      children: [
        // Floating pill search bar
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: border),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
            ),
            child: Row(
              children: [
                if (!isWide)
                  Builder(
                    builder: (context) => IconButton(
                      icon: const Icon(Icons.menu_rounded),
                      tooltip: 'Menü öffnen',
                      onPressed: () => Scaffold.of(context).openDrawer(),
                    ),
                  )
                else
                  const Padding(
                    padding: EdgeInsets.only(left: 14, right: 6),
                    child: Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: Colors.grey,
                    ),
                  ),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'In $folderTitle suchen…',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onSubmitted: (value) {
                      setState(() => searchQuery = value.trim());
                      fetchEmails();
                    },
                  ),
                ),
                if (searchQuery.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 19),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => searchQuery = '');
                      fetchEmails();
                    },
                  ),
                IconButton(
                  icon: isSyncing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync_rounded, size: 20),
                  tooltip: 'Synchronisieren',
                  onPressed: isSyncing ? null : _refreshEmails,
                ),
                if (isWide)
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded, size: 22),
                    tooltip: 'Inbox nach innen einklappen',
                    onPressed: () {
                      setState(() => _isInboxCollapsed = true);
                    },
                  ),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),

        // Segmented Tabs + Filter Chips
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Row(
            children: [
              if (currentFolder == 'inbox') ...[
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildSegmentPill('Relevant', showRelevant, () {
                        setState(() => showRelevant = true);
                      }),
                      _buildSegmentPill('Sonstige', !showRelevant, () {
                        setState(() => showRelevant = false);
                      }),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['Alle', 'Ungelesen', 'Anhänge'].map((filter) {
                      final active = currentFilter == filter;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(
                            filter,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: active
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                          selected: active,
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) =>
                              setState(() => currentFilter = filter),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Mail Feed
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refreshEmails,
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : groupedItems.isEmpty
                ? ListView(
                    children: [
                      const SizedBox(height: 120),
                      Icon(
                        Icons.mark_email_read_outlined,
                        size: 56,
                        color: Colors.grey.withValues(alpha: 0.5),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: Text(
                          'Alles erledigt in $folderTitle',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Center(
                        child: Text(
                          'Nach unten ziehen zum Synchronisieren',
                          style: TextStyle(color: Colors.grey, fontSize: 13),
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 88),
                    itemCount: groupedItems.length,
                    itemBuilder: (context, index) {
                      final item = groupedItems[index];
                      if (item is String) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(18, 12, 16, 4),
                          child: Text(
                            item.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: isDark
                                  ? Colors.grey.shade400
                                  : Colors.grey.shade600,
                            ),
                          ),
                        );
                      }

                      final email = item as EmailModel;
                      return EmailListTile(
                        email: email,
                        isSelected: isWide && selectedEmail?.id == email.id,
                        onArchive: () => _moveEmail(email, 'archive'),
                        onDelete: () => _deleteEmail(email),
                        onTap: () async {
                          _markAsRead(email);
                          final readEmail = email.copyWith(isRead: true);
                          if (isWide) {
                            setState(() => selectedEmail = readEmail);
                          } else {
                            final action = await Navigator.push<String>(
                              context,
                              MaterialPageRoute(
                                builder: (context) => EmailDetailScreen(
                                  email: readEmail,
                                  accountId: selectedAccount?.id,
                                ),
                              ),
                            );
                            if (!mounted) return;
                            if (action == 'deleted' ||
                                action == 'archived' ||
                                action == 'moved') {
                              setState(() {
                                emails.removeWhere((e) => e.id == email.id);
                              });
                              fetchFolderCounts();
                            }
                          }
                        },
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildSegmentPill(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: active ? Colors.white : Colors.grey,
          ),
        ),
      ),
    );
  }

  Widget _buildReadingPane() {
    if (selectedEmail == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.mark_email_unread_outlined,
                size: 34,
                color: AppColors.primaryLight,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Wähle eine Nachricht zum Lesen',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            const Text(
              'Klicke links auf eine E-Mail oder verfasse eine neue Nachricht.',
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ],
        ),
      );
    }

    final current = selectedEmail!;
    return EmailDetailView(
      email: current,
      accountId: selectedAccount?.id,
      isBusy: isDetailBusy,
      onArchive: () => _moveEmail(current, 'archive'),
      onDelete: () => _deleteEmail(current),
      onMoveToFolder: (folder) => _moveEmail(current, folder),
    );
  }
}

class _PaneResizer extends StatefulWidget {
  final Color borderColor;
  final ValueChanged<double> onDrag;

  const _PaneResizer({required this.borderColor, required this.onDrag});

  @override
  State<_PaneResizer> createState() => _PaneResizerState();
}

class _PaneResizerState extends State<_PaneResizer> {
  bool _isHovering = false;
  bool _isDragging = false;

  @override
  Widget build(BuildContext context) {
    final active = _isHovering || _isDragging;
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) => setState(() => _isHovering = true),
      onExit: (_) => setState(() => _isHovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (_) => setState(() => _isDragging = true),
        onHorizontalDragEnd: (_) => setState(() => _isDragging = false),
        onHorizontalDragCancel: () => setState(() => _isDragging = false),
        onHorizontalDragUpdate: (details) => widget.onDrag(details.delta.dx),
        child: SizedBox(
          width: 10,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: active ? 3 : 1,
                color: active ? AppColors.primaryLight : widget.borderColor,
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: active ? 6 : 4,
                height: active ? 44 : 28,
                decoration: BoxDecoration(
                  color: active
                      ? AppColors.primaryLight
                      : widget.borderColor.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
