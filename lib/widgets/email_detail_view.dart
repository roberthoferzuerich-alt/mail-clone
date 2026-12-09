import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import '../models/email_model.dart';
import '../screens/compose_email_screen.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/attachment_opener.dart';
import '../utils/date_formatter.dart';

enum AttachmentMenuAction { preview, markdown, text, excel, saveAs }

class EmailDetailView extends StatefulWidget {
  final EmailModel email;
  final int? accountId;
  final bool isBusy;
  final VoidCallback onArchive;
  final VoidCallback onDelete;
  final ValueChanged<String> onMoveToFolder;
  final Future<void> Function(
    int index,
    MailAttachment attachment, {
    AttachmentMenuAction action,
  })?
  onAttachmentAction;

  const EmailDetailView({
    super.key,
    required this.email,
    this.accountId,
    this.isBusy = false,
    required this.onArchive,
    required this.onDelete,
    required this.onMoveToFolder,
    this.onAttachmentAction,
  });

  @override
  State<EmailDetailView> createState() => _EmailDetailViewState();
}

class _EmailDetailViewState extends State<EmailDetailView> {
  final ApiService _apiService = ApiService();
  int? _downloadingIndex;

  bool _isImage(String mime, String name) {
    final m = mime.toLowerCase();
    final n = name.toLowerCase();
    return m.startsWith('image/') ||
        n.endsWith('.png') ||
        n.endsWith('.jpg') ||
        n.endsWith('.jpeg') ||
        n.endsWith('.gif') ||
        n.endsWith('.webp');
  }

  bool _isMarkdownFile(String mime, String name) {
    final m = mime.toLowerCase();
    final n = name.toLowerCase();
    return m == 'text/markdown' ||
        n.endsWith('.md') ||
        n.endsWith('.markdown');
  }

  bool _isEditableText(String mime, String name) {
    final m = mime.toLowerCase();
    final n = name.toLowerCase();
    return m.startsWith('text/') ||
        m == 'application/json' ||
        m == 'application/xml' ||
        n.endsWith('.txt') ||
        n.endsWith('.md') ||
        n.endsWith('.csv') ||
        n.endsWith('.json') ||
        n.endsWith('.xml') ||
        n.endsWith('.log');
  }

  Future<void> _handleAttachmentAction(
    int index,
    MailAttachment att, {
    required AttachmentMenuAction action,
  }) async {
    if (_downloadingIndex != null) return;
    setState(() => _downloadingIndex = index);

    try {
      if (widget.onAttachmentAction != null) {
        await widget.onAttachmentAction!(index, att, action: action);
        return;
      }

      final result = await _apiService.downloadAttachment(
        emailId: widget.email.id,
        index: index,
        fallbackMime: att.mime ?? 'application/octet-stream',
      );
      if (!mounted) return;

      switch (action) {
        case AttachmentMenuAction.markdown:
          await _showTextEditorDialog(
            att.name,
            result.bytes,
            result.mimeType,
            initialPreviewMarkdown: true,
            allowMarkdownToggle: true,
          );
          return;
        case AttachmentMenuAction.text:
          await _showTextEditorDialog(
            att.name,
            result.bytes,
            result.mimeType,
            initialPreviewMarkdown: false,
            allowMarkdownToggle: true,
          );
          return;
        case AttachmentMenuAction.excel:
          await _handleOpenAsExcel(att.name, result.bytes, result.mimeType);
          return;
        case AttachmentMenuAction.saveAs:
          await _showSaveAsDialog(att.name, result.bytes, result.mimeType);
          return;
        case AttachmentMenuAction.preview:
          if (_isImage(result.mimeType, att.name)) {
            await _showImagePreviewDialog(
              att.name,
              result.bytes,
              result.mimeType,
            );
          } else if (_isMarkdownFile(result.mimeType, att.name)) {
            await _showTextEditorDialog(
              att.name,
              result.bytes,
              result.mimeType,
              initialPreviewMarkdown: true,
              allowMarkdownToggle: true,
            );
          } else if (_isEditableText(result.mimeType, att.name)) {
            await _showTextEditorDialog(
              att.name,
              result.bytes,
              result.mimeType,
              initialPreviewMarkdown: false,
              allowMarkdownToggle: true,
            );
          } else {
            await openAttachmentBytes(
              bytes: result.bytes,
              fileName: att.name,
              mimeType: result.mimeType,
              forceDownload: false,
            );
          }
      }
    } catch (e) {
      if (!mounted) return;
      final message = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            message,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _downloadingIndex = null);
      }
    }
  }

  Future<void> _showSaveAsDialog(
    String defaultName,
    Uint8List bytes,
    String mimeType,
  ) async {
    final controller = TextEditingController(text: defaultName);
    final chosenName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Speichern unter ...',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Dateiname',
            prefixIcon: Icon(Icons.insert_drive_file_outlined),
          ),
          onSubmitted: (v) => Navigator.pop(dialogContext, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Abbrechen'),
          ),
          FilledButton.icon(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            icon: const Icon(Icons.save_alt_rounded, size: 18),
            label: const Text('Speichern'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (chosenName == null || chosenName.isEmpty || !mounted) return;
    await openAttachmentBytes(
      bytes: bytes,
      fileName: chosenName,
      mimeType: mimeType,
      forceDownload: true,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('„$chosenName“ heruntergeladen'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _handleOpenAsExcel(
    String fileName,
    Uint8List bytes,
    String mimeType,
  ) async {
    final lower = fileName.toLowerCase();
    final isZipOrBinaryExcel =
        lower.endsWith('.xlsx') ||
        lower.endsWith('.xls') ||
        (bytes.length >= 2 && bytes[0] == 0x50 && bytes[1] == 0x4B);

    if (isZipOrBinaryExcel) {
      await openAttachmentBytes(
        bytes: bytes,
        fileName: fileName,
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        forceDownload: true,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '„$fileName“ für Excel heruntergeladen (lokal mit Excel öffnen)',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    // Parse CSV/TSV/delimited text into a clean interactive spreadsheet table.
    final content = utf8.decode(bytes, allowMalformed: true);
    final lines = const LineSplitter()
        .convert(content)
        .where((l) => l.trim().isNotEmpty)
        .toList();

    if (lines.isEmpty) {
      await _showTextEditorDialog(
        fileName,
        bytes,
        mimeType,
        initialPreviewMarkdown: false,
        allowMarkdownToggle: false,
      );
      return;
    }

    final firstLine = lines.first;
    final delimiter = firstLine.contains(';')
        ? ';'
        : (firstLine.contains('\t') ? '\t' : ',');
    final rows = lines
        .map((line) => line.split(delimiter).map((c) => c.trim()).toList())
        .toList();
    final maxCols = rows.fold<int>(
      1,
      (max, row) => row.length > max ? row.length : max,
    );
    final header = List<String>.generate(
      maxCols,
      (i) => i < rows.first.length && rows.first[i].isNotEmpty
          ? rows.first[i]
          : 'Spalte ${i + 1}',
    );
    final dataRows = rows.length > 1 ? rows.sublist(1) : <List<String>>[];

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960, maxHeight: 700),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 10, 12),
                child: Row(
                  children: [
                    const Icon(
                      Icons.table_chart_outlined,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '$fileName (Excel-Tabellenansicht)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => openAttachmentBytes(
                        bytes: bytes,
                        fileName: lower.endsWith('.csv')
                            ? fileName
                            : '$fileName.csv',
                        mimeType: 'text/csv;charset=utf-8',
                        forceDownload: true,
                      ),
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('Für Excel laden'),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(dialogContext),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStatePropertyAll(
                        AppColors.success.withValues(alpha: 0.12),
                      ),
                      columns: header
                          .map(
                            (h) => DataColumn(
                              label: Text(
                                h,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                      rows: dataRows
                          .map(
                            (row) => DataRow(
                              cells: List<DataCell>.generate(
                                maxCols,
                                (i) => DataCell(
                                  SelectableText(i < row.length ? row[i] : ''),
                                ),
                              ),
                            ),
                          )
                          .toList(),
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

  Future<void> _showImagePreviewDialog(
    String fileName,
    Uint8List bytes,
    String mimeType,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900, maxHeight: 720),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 10, 12),
                child: Row(
                  children: [
                    const Icon(Icons.image_outlined, color: AppColors.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => openAttachmentBytes(
                        bytes: bytes,
                        fileName: fileName,
                        mimeType: mimeType,
                        forceDownload: true,
                      ),
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('Herunterladen'),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(dialogContext),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Image.memory(bytes, fit: BoxFit.contain),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showTextEditorDialog(
    String fileName,
    Uint8List bytes,
    String mimeType, {
    required bool initialPreviewMarkdown,
    required bool allowMarkdownToggle,
  }) async {
    final controller = TextEditingController(
      text: utf8.decode(bytes, allowMalformed: true),
    );
    bool isPreview = initialPreviewMarkdown;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = Theme.of(context).colorScheme.onSurface;
    final maxDialogHeight = MediaQuery.sizeOf(context).height * 0.88;
    final scrollController = ScrollController();

    final markdownStyle = MarkdownStyleSheet.fromTheme(Theme.of(context))
        .copyWith(
          p: TextStyle(color: textColor, fontSize: 15, height: 1.55),
          h1: TextStyle(
            color: textColor,
            fontSize: 24,
            fontWeight: FontWeight.bold,
            height: 1.35,
          ),
          h2: TextStyle(
            color: textColor,
            fontSize: 20,
            fontWeight: FontWeight.bold,
            height: 1.35,
          ),
          h3: TextStyle(
            color: textColor,
            fontSize: 17,
            fontWeight: FontWeight.w600,
            height: 1.4,
          ),
          strong: TextStyle(color: textColor, fontWeight: FontWeight.bold),
          em: TextStyle(color: textColor, fontStyle: FontStyle.italic),
          listBullet: TextStyle(color: textColor, fontSize: 15),
          code: TextStyle(
            fontFamily: 'monospace',
            fontFamilyFallback: const ['Consolas', 'Courier New'],
            fontSize: 13.5,
            color: isDark ? Colors.amber.shade200 : Colors.deepOrange.shade800,
            backgroundColor: isDark
                ? Colors.white.withValues(alpha: 0.1)
                : Colors.black.withValues(alpha: 0.06),
          ),
          codeblockPadding: const EdgeInsets.all(14),
          codeblockDecoration: BoxDecoration(
            color: isDark
                ? Colors.black.withValues(alpha: 0.35)
                : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: textColor.withValues(alpha: 0.15)),
          ),
          blockquotePadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 8,
          ),
          blockquoteDecoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.08),
            border: const Border(
              left: BorderSide(color: AppColors.primary, width: 4),
            ),
            borderRadius: const BorderRadius.only(
              topRight: Radius.circular(6),
              bottomRight: Radius.circular(6),
            ),
          ),
          tableHead: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
          tableBody: TextStyle(color: textColor, fontSize: 14),
          tableBorder: TableBorder.all(
            color: textColor.withValues(alpha: 0.2),
            width: 1,
          ),
          tableCellsPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
          horizontalRuleDecoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: textColor.withValues(alpha: 0.2)),
            ),
          ),
        );

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => Dialog(
          insetPadding: const EdgeInsets.all(20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 960,
              maxHeight: maxDialogHeight,
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 10, 12),
                  child: Row(
                    children: [
                      Icon(
                        isPreview
                            ? Icons.article_outlined
                            : Icons.edit_document,
                        color: AppColors.primaryLight,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      if (allowMarkdownToggle) ...[
                        SegmentedButton<bool>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment<bool>(
                              value: true,
                              icon: Icon(Icons.visibility_outlined, size: 16),
                              label: Text('Markdown'),
                            ),
                            ButtonSegment<bool>(
                              value: false,
                              icon: Icon(Icons.edit_outlined, size: 16),
                              label: Text('Text'),
                            ),
                          ],
                          selected: {isPreview},
                          onSelectionChanged: (selection) {
                            setDialogState(() => isPreview = selection.first);
                          },
                        ),
                        const SizedBox(width: 8),
                      ],
                      FilledButton.icon(
                        onPressed: () async {
                          final editedBytes = Uint8List.fromList(
                            utf8.encode(controller.text),
                          );
                          await openAttachmentBytes(
                            bytes: editedBytes,
                            fileName: fileName,
                            mimeType: mimeType,
                            forceDownload: true,
                          );
                          if (dialogContext.mounted) {
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '„$fileName“ gespeichert / heruntergeladen',
                                ),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.save_alt_rounded, size: 18),
                        label: const Text('Speichern'),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(dialogContext),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: isPreview
                      ? Scrollbar(
                          controller: scrollController,
                          thumbVisibility: true,
                          child: SingleChildScrollView(
                            controller: scrollController,
                            padding: const EdgeInsets.all(24),
                            child: MarkdownBody(
                              data: controller.text.isEmpty
                                  ? '*Leeres Dokument*'
                                  : controller.text,
                              selectable: true,
                              styleSheet: markdownStyle,
                            ),
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.all(16),
                          child: TextField(
                            controller: controller,
                            maxLines: null,
                            expands: true,
                            textAlignVertical: TextAlignVertical.top,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontFamilyFallback: ['Consolas', 'Courier New'],
                              fontSize: 13.5,
                              height: 1.5,
                            ),
                            decoration: const InputDecoration(
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    scrollController.dispose();
    controller.dispose();
  }

  (IconData, Color) _attachmentVisual(MailAttachment att) {
    final mime = (att.mime ?? '').toLowerCase();
    final name = att.name.toLowerCase();
    if (mime == 'application/pdf' || name.endsWith('.pdf')) {
      return (Icons.picture_as_pdf_rounded, AppColors.danger);
    }
    if (_isImage(mime, name)) {
      return (Icons.image_outlined, AppColors.accent);
    }
    if (mime.contains('spreadsheet') ||
        mime.contains('excel') ||
        name.endsWith('.xlsx') ||
        name.endsWith('.csv')) {
      return (Icons.table_chart_outlined, AppColors.success);
    }
    if (mime.contains('zip') ||
        mime.contains('archive') ||
        name.endsWith('.zip')) {
      return (Icons.folder_zip_outlined, AppColors.warning);
    }
    return (Icons.insert_drive_file_outlined, AppColors.primaryLight);
  }

  void _openCompose(BuildContext context, {required bool forward}) {
    final email = widget.email;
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
          accountId: widget.accountId,
          initialTo: forward ? '' : email.sender,
          initialSubject: subject,
          initialBody: quotedBody,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final email = widget.email;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final subtleText = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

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
                onPressed: widget.isBusy ? null : widget.onArchive,
              ),
              const SizedBox(width: 6),
              PopupMenuButton<String>(
                tooltip: 'In Ordner verschieben',
                enabled: !widget.isBusy,
                onSelected: widget.onMoveToFolder,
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
                onPressed: widget.isBusy ? null : widget.onDelete,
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
                              style: TextStyle(color: subtleText, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        formatEmailDateTime(email.date),
                        style: TextStyle(color: subtleText, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (email.attachments.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Icon(
                        Icons.attach_file_rounded,
                        size: 16,
                        color: subtleText,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${email.attachments.length} ${email.attachments.length == 1 ? 'Anhang' : 'Anhänge'}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: subtleText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: email.attachments.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final att = entry.value;
                      final isLoading = _downloadingIndex == idx;
                      final (icon, iconColor) = _attachmentVisual(att);
                      final sizeLabel = att.formattedSize;

                      return Material(
                        color: surface,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          onTap: isLoading
                              ? null
                              : () => _handleAttachmentAction(
                                  idx,
                                  att,
                                  action: AttachmentMenuAction.preview,
                                ),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 320),
                            padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: iconColor.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  alignment: Alignment.center,
                                  child: isLoading
                                      ? SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: iconColor,
                                          ),
                                        )
                                      : Icon(icon, size: 18, color: iconColor),
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        att.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: onSurface,
                                        ),
                                      ),
                                      if (sizeLabel.isNotEmpty)
                                        Text(
                                          sizeLabel,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: subtleText,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 4),
                                IconButton(
                                  icon: const Icon(
                                    Icons.visibility_outlined,
                                    size: 19,
                                    color: AppColors.primaryLight,
                                  ),
                                  tooltip: 'Ansehen',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: isLoading
                                      ? null
                                      : () => _handleAttachmentAction(
                                          idx,
                                          att,
                                          action: AttachmentMenuAction.preview,
                                        ),
                                ),
                                PopupMenuButton<AttachmentMenuAction>(
                                  enabled: !isLoading,
                                  tooltip: 'Anhang-Optionen',
                                  icon: Icon(
                                    Icons.arrow_drop_down_rounded,
                                    size: 24,
                                    color: subtleText,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  onSelected: (selectedAction) =>
                                      _handleAttachmentAction(
                                        idx,
                                        att,
                                        action: selectedAction,
                                      ),
                                  itemBuilder: (context) => const [
                                    PopupMenuItem(
                                      value: AttachmentMenuAction.markdown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.article_outlined,
                                            size: 18,
                                            color: AppColors.primaryLight,
                                          ),
                                          SizedBox(width: 10),
                                          Flexible(
                                            child: Text(
                                              'als Markdown ansehen',
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: AttachmentMenuAction.text,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.notes_rounded,
                                            size: 18,
                                            color: AppColors.accent,
                                          ),
                                          SizedBox(width: 10),
                                          Flexible(
                                            child: Text(
                                              'als Text ansehen',
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: AttachmentMenuAction.excel,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.table_chart_outlined,
                                            size: 18,
                                            color: AppColors.success,
                                          ),
                                          SizedBox(width: 10),
                                          Flexible(
                                            child: Text(
                                              'als Excel ansehen',
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    PopupMenuDivider(),
                                    PopupMenuItem(
                                      value: AttachmentMenuAction.saveAs,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.save_alt_rounded,
                                            size: 18,
                                          ),
                                          SizedBox(width: 10),
                                          Flexible(
                                            child: Text(
                                              'Speichern unter ...',
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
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
