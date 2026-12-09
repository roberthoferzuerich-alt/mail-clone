import 'package:flutter/material.dart';
import '../models/mail_account.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'add_account_screen.dart';

class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key});

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  final ApiService _apiService = ApiService();
  List<MailAccount> accounts = [];
  bool isLoading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchAccounts();
  }

  Future<void> _fetchAccounts() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });
    try {
      final fetched = await _apiService.fetchAccounts();
      if (!mounted) return;
      setState(() => accounts = fetched);
    } catch (_) {
      if (!mounted) return;
      setState(() => errorMessage = 'Konten konnten nicht geladen werden.');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _openAddOrEdit([MailAccount? account]) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => AddAccountScreen(existingAccount: account),
      ),
    );
    if (result == true && mounted) {
      _fetchAccounts();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'E-Mail-Konten',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddOrEdit(),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Konto hinzufügen'),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(errorMessage!),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _fetchAccounts,
                    child: const Text('Erneut versuchen'),
                  ),
                ],
              ),
            )
          : accounts.isEmpty
          ? const Center(
              child: Text(
                'Noch kein E-Mail-Konto verbunden.',
                style: TextStyle(color: Colors.grey),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: accounts.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final acc = accounts[index];
                return Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: acc.isGmail
                            ? const LinearGradient(
                                colors: [Color(0xFFEF4444), Color(0xFFF97316)],
                              )
                            : AppColors.avatarGradientFor(acc.email),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        acc.avatarInitial,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    title: Text(
                      acc.email,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${acc.isGmail ? 'Google' : 'IMAP'} • ${acc.imapHost}:${acc.imapPort}',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _openAddOrEdit(acc),
                  ),
                );
              },
            ),
    );
  }
}
