import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class ComposeEmailScreen extends StatefulWidget {
  final String? initialTo;
  final String? initialSubject;
  final String? initialBody;
  final int? accountId;

  const ComposeEmailScreen({
    super.key,
    this.initialTo,
    this.initialSubject,
    this.initialBody,
    this.accountId,
  });

  @override
  State<ComposeEmailScreen> createState() => _ComposeEmailScreenState();
}

class _ComposeEmailScreenState extends State<ComposeEmailScreen> {
  final _formKey = GlobalKey<FormState>();
  final _toController = TextEditingController();
  final _subjectController = TextEditingController();
  final _bodyController = TextEditingController();
  final _apiService = ApiService();

  bool isSending = false;
  bool isPreviewMode = false;
  String? sendError;
  List<PlatformFile> attachedFiles = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialTo != null) {
      _toController.text = widget.initialTo!;
    }
    if (widget.initialSubject != null) {
      _subjectController.text = widget.initialSubject!;
    }
    if (widget.initialBody != null) {
      _bodyController.text = widget.initialBody!;
    }
  }

  @override
  void dispose() {
    _toController.dispose();
    _subjectController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  void _insertMarkdown(String prefix, [String suffix = '']) {
    final text = _bodyController.text;
    final selection = _bodyController.selection;

    if (selection.isValid && selection.start >= 0 && selection.end >= 0) {
      final selectedText = text.substring(selection.start, selection.end);
      final newText = text.replaceRange(
        selection.start,
        selection.end,
        '$prefix$selectedText$suffix',
      );
      _bodyController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(
          offset:
              selection.start +
              prefix.length +
              selectedText.length +
              suffix.length,
        ),
      );
    } else {
      final newText = text + prefix + suffix;
      _bodyController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(
          offset: newText.length - suffix.length,
        ),
      );
    }
  }

  Future<void> _pickFiles() async {
    final result = await FilePicker.pickFiles();
    if (!mounted) return;
    if (result.isNotEmpty) {
      setState(() {
        attachedFiles.addAll(result);
      });
    }
  }

  Future<void> _sendEmail() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      isSending = true;
      sendError = null;
    });

    try {
      await _apiService.sendEmail(
        to: _toController.text.trim(),
        subject: _subjectController.text.trim(),
        body: _bodyController.text,
        accountId: widget.accountId,
        attachments: attachedFiles,
      );

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('E-Mail erfolgreich versendet!'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          sendError = e.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) {
        setState(() => isSending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final toolbarIconColor = isDark ? Colors.white70 : Colors.grey.shade700;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Neue Nachricht',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.attach_file_rounded),
            tooltip: 'Anhang hinzufügen',
            onPressed: _pickFiles,
          ),
          IconButton(
            icon: Icon(
              isPreviewMode ? Icons.edit_rounded : Icons.visibility_outlined,
            ),
            tooltip: isPreviewMode ? 'Bearbeiten' : 'Vorschau',
            onPressed: () {
              setState(() => isPreviewMode = !isPreviewMode);
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12, left: 4),
            child: FilledButton.icon(
              onPressed: isSending ? null : _sendEmail,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: isSending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 17),
              label: const Text('Senden'),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              if (sendError != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.danger.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.error_outline_rounded,
                          color: AppColors.danger,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SelectableText(
                          sendError!,
                          style: const TextStyle(
                            color: AppColors.danger,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.copy_rounded,
                          size: 18,
                          color: AppColors.danger,
                        ),
                        tooltip: 'Fehlermeldung kopieren',
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: sendError!));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Fehlermeldung kopiert'),
                              behavior: SnackBarBehavior.floating,
                              duration: Duration(seconds: 1),
                            ),
                          );
                        },
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.danger,
                        ),
                        tooltip: 'Schließen',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => sendError = null),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Container(
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: TextFormField(
                        controller: _toController,
                        decoration: const InputDecoration(
                          labelText: 'An',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                        ),
                        keyboardType: TextInputType.emailAddress,
                        validator: (value) =>
                            (value == null ||
                                value.isEmpty ||
                                !value.contains('@'))
                            ? 'Bitte gültige E-Mail eingeben'
                            : null,
                      ),
                    ),
                    Divider(height: 1, color: border),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: TextFormField(
                        controller: _subjectController,
                        decoration: const InputDecoration(
                          labelText: 'Betreff',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                        ),
                        validator: (value) => (value == null || value.isEmpty)
                            ? 'Betreff fehlt'
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
              if (attachedFiles.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: attachedFiles.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final file = attachedFiles[index];
                      return InputChip(
                        avatar: const Icon(Icons.attach_file_rounded, size: 16),
                        label: Text(
                          file.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onDeleted: () {
                          setState(() => attachedFiles.removeAt(index));
                        },
                      );
                    },
                  ),
                ),
              ],
              if (!isPreviewMode) ...[
                const SizedBox(height: 10),
                Container(
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(Icons.format_bold, color: toolbarIconColor),
                        onPressed: () => _insertMarkdown('**', '**'),
                        tooltip: 'Fett',
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.format_italic,
                          color: toolbarIconColor,
                        ),
                        onPressed: () => _insertMarkdown('*', '*'),
                        tooltip: 'Kursiv',
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.format_list_bulleted,
                          color: toolbarIconColor,
                        ),
                        onPressed: () => _insertMarkdown('- '),
                        tooltip: 'Liste',
                      ),
                      IconButton(
                        icon: Icon(Icons.code, color: toolbarIconColor),
                        onPressed: () => _insertMarkdown('`', '`'),
                        tooltip: 'Code',
                      ),
                      IconButton(
                        icon: Icon(Icons.link, color: toolbarIconColor),
                        onPressed: () => _insertMarkdown('[', '](url)'),
                        tooltip: 'Link',
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.table_chart_outlined,
                          color: toolbarIconColor,
                        ),
                        onPressed: () => _insertMarkdown(
                          '\n| Kopf 1 | Kopf 2 | Kopf 3 |\n| :--- | :--- | :--- |\n| Wert 1 | Wert 2 | Wert 3 |\n',
                        ),
                        tooltip: 'Tabelle',
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border),
                  ),
                  child: isPreviewMode
                      ? SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: MarkdownBody(
                            data: _bodyController.text.isEmpty
                                ? '*Kein Text eingegeben*'
                                : _bodyController.text,
                            styleSheet: MarkdownStyleSheet(
                              p: TextStyle(
                                fontSize: 15.5,
                                height: 1.6,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.all(14),
                          child: TextFormField(
                            controller: _bodyController,
                            decoration: const InputDecoration(
                              hintText:
                                  'Nachricht schreiben (Markdown unterstützt)…',
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                            ),
                            maxLines: null,
                            expands: true,
                            textAlignVertical: TextAlignVertical.top,
                            validator: (value) =>
                                (value == null || value.isEmpty)
                                ? 'Nachricht darf nicht leer sein'
                                : null,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
