import 'package:flutter/material.dart';
import '../models/email_model.dart';
import '../services/api_service.dart';
import '../services/database_service.dart';
import '../widgets/email_detail_view.dart';

class EmailDetailScreen extends StatefulWidget {
  final EmailModel email;
  final int? accountId;

  const EmailDetailScreen({super.key, required this.email, this.accountId});

  @override
  State<EmailDetailScreen> createState() => _EmailDetailScreenState();
}

class _EmailDetailScreenState extends State<EmailDetailScreen> {
  final ApiService _apiService = ApiService();
  final DatabaseService _databaseService = DatabaseService();
  bool _isBusy = false;

  Future<void> _moveToFolder(String folder) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await _apiService.moveEmail(widget.email.id, folder);
      await _databaseService.moveEmail(widget.email.id, folder);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            folder == 'archive'
                ? 'E-Mail ins Archiv verschoben'
                : 'E-Mail verschoben',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context, folder == 'archive' ? 'archived' : 'moved');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Fehler beim Verschieben: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _deleteEmail() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await _apiService.deleteEmail(widget.email.id);
      await _databaseService.deleteEmail(widget.email.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('E-Mail gelöscht'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context, 'deleted');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Fehler beim Löschen: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nachricht')),
      body: EmailDetailView(
        email: widget.email,
        accountId: widget.accountId,
        isBusy: _isBusy,
        onArchive: () => _moveToFolder('archive'),
        onDelete: _deleteEmail,
        onMoveToFolder: _moveToFolder,
      ),
    );
  }
}
