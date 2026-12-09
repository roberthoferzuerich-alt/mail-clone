import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../models/email_model.dart';
import '../models/mail_account.dart';
import 'auth_service.dart';

class ApiService {
  final AuthService _authService;

  ApiService({AuthService? authService})
    : _authService = authService ?? AuthService();

  Future<Map<String, String>> _headers({bool jsonContent = false}) async {
    final token = await _authService.getToken();
    return {
      'Accept': 'application/json',
      if (jsonContent) 'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Uri _uri(String path, [Map<String, String>? queryParameters]) {
    final base = Uri.parse('${ApiConfig.baseUrl}$path');
    if (queryParameters == null || queryParameters.isEmpty) return base;
    return base.replace(queryParameters: queryParameters);
  }

  Future<Map<String, dynamic>?> fetchUser() async {
    final response = await http
        .get(_uri('/user'), headers: await _headers())
        .timeout(ApiConfig.defaultTimeout);
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    return null;
  }

  Future<List<MailAccount>> fetchAccounts() async {
    final response = await http
        .get(_uri('/mail-accounts'), headers: await _headers())
        .timeout(ApiConfig.defaultTimeout);
    if (response.statusCode == 200) {
      final list = jsonDecode(response.body) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(MailAccount.fromJson)
          .toList();
    }
    throw Exception('Fehler beim Laden der Konten (${response.statusCode})');
  }

  Future<void> saveAccount({
    int? existingId,
    required String email,
    String? password,
    required String imapHost,
    required int imapPort,
    required String smtpHost,
    required int smtpPort,
  }) async {
    final isEdit = existingId != null;
    final uri = _uri(isEdit ? '/mail-accounts/$existingId' : '/mail-accounts');
    final body = <String, dynamic>{
      'email': email,
      'imap_host': imapHost,
      'imap_port': imapPort,
      'smtp_host': smtpHost,
      'smtp_port': smtpPort,
      if (!isEdit || (password != null && password.isNotEmpty))
        'password': password ?? '',
    };

    final headers = await _headers(jsonContent: true);
    final response = isEdit
        ? await http
              .put(uri, headers: headers, body: jsonEncode(body))
              .timeout(ApiConfig.defaultTimeout)
        : await http
              .post(uri, headers: headers, body: jsonEncode(body))
              .timeout(ApiConfig.defaultTimeout);

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('Fehler ${response.statusCode}: ${response.body}');
    }
  }

  Future<void> deleteAccount(int id) async {
    final response = await http
        .delete(_uri('/mail-accounts/$id'), headers: await _headers())
        .timeout(ApiConfig.defaultTimeout);
    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception(
        'Konto konnte nicht gelöscht werden (${response.statusCode})',
      );
    }
  }

  Future<Map<String, int>> fetchFolderCounts({int? accountId}) async {
    final query = <String, String>{
      if (accountId != null) 'account_id': accountId.toString(),
    };
    final response = await http
        .get(_uri('/emails/counts', query), headers: await _headers())
        .timeout(ApiConfig.defaultTimeout);
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return data.map(
        (key, value) => MapEntry(
          key,
          value is int ? value : int.tryParse(value.toString()) ?? 0,
        ),
      );
    }
    throw Exception(
      'Fehler beim Laden der Ordnerzähler (${response.statusCode})',
    );
  }

  Future<List<EmailModel>> fetchEmails({
    required String folder,
    String search = '',
    int? accountId,
  }) async {
    final query = <String, String>{
      'folder': folder,
      if (search.isNotEmpty) 'search': search,
      if (accountId != null) 'account_id': accountId.toString(),
    };
    final response = await http
        .get(_uri('/emails', query), headers: await _headers())
        .timeout(ApiConfig.defaultTimeout);
    if (response.statusCode == 200) {
      final list = jsonDecode(response.body) as List<dynamic>;
      return list.whereType<Map<String, dynamic>>().map((raw) {
        final email = EmailModel.fromJson(raw);
        if (email.mailAccountId == null && accountId != null) {
          return email.copyWith(mailAccountId: accountId);
        }
        return email;
      }).toList();
    }
    throw Exception('Fehler beim Laden der E-Mails (${response.statusCode})');
  }

  Future<String?> syncImap({int? accountId}) async {
    if (accountId == null) return null;
    final response = await http
        .get(
          _uri('/imap/sync', {'account_id': accountId.toString()}),
          headers: await _headers(),
        )
        .timeout(const Duration(seconds: 25));
    if (response.statusCode == 200) {
      try {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['message']?.toString();
      } catch (_) {
        return null;
      }
    }
    String errorMsg = 'HTTP ${response.statusCode}';
    try {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      errorMsg = (data['error'] ?? data['message'] ?? errorMsg).toString();
    } catch (_) {}
    throw Exception('IMAP-Sync fehlgeschlagen: $errorMsg');
  }

  Future<void> deleteEmail(int id) async {
    final response = await http
        .delete(_uri('/emails/$id'), headers: await _headers())
        .timeout(ApiConfig.defaultTimeout);
    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception('Fehler beim Löschen (${response.statusCode})');
    }
  }

  Future<void> moveEmail(int id, String folder) async {
    final response = await http
        .patch(
          _uri('/emails/$id/move'),
          headers: await _headers(jsonContent: true),
          body: jsonEncode({'folder': folder}),
        )
        .timeout(ApiConfig.defaultTimeout);
    if (response.statusCode != 200) {
      throw Exception('Fehler beim Verschieben (${response.statusCode})');
    }
  }

  Future<void> markAsRead(int id) async {
    final response = await http
        .patch(_uri('/emails/$id/read'), headers: await _headers())
        .timeout(ApiConfig.defaultTimeout);
    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception(
        'Fehler beim Markieren als gelesen (${response.statusCode})',
      );
    }
  }

  Future<({Uint8List bytes, String mimeType})> downloadAttachment({
    required int emailId,
    required int index,
    String fallbackMime = 'application/octet-stream',
  }) async {
    final response = await http
        .get(
          _uri('/emails/$emailId/attachments/$index'),
          headers: await _headers(),
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode == 200) {
      final headerMime = response.headers['content-type']
          ?.split(';')
          .first
          .trim();
      final mime = (headerMime != null && headerMime.isNotEmpty)
          ? headerMime
          : fallbackMime;
      return (bytes: response.bodyBytes, mimeType: mime);
    }

    String message = 'HTTP ${response.statusCode}';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        message = (decoded['message'] ?? decoded['error'] ?? message)
            .toString();
      }
    } catch (_) {}
    throw Exception('Anhang konnte nicht geladen werden: $message');
  }

  Future<void> sendEmail({
    required String to,
    required String subject,
    required String body,
    int? accountId,
    List<PlatformFile> attachments = const [],
  }) async {
    final request = http.MultipartRequest('POST', _uri('/emails'));
    request.headers.addAll(await _headers());

    // The mail-clone-backend expects the recipient address under 'sender'.
    request.fields['sender'] = to;
    request.fields['subject'] = subject;
    request.fields['body'] = body;
    if (accountId != null) {
      request.fields['account_id'] = accountId.toString();
    }

    for (final file in attachments) {
      if (!kIsWeb && file.path != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'attachments[]',
            file.path!,
            filename: file.name,
          ),
        );
      } else {
        final bytes = await file.readAsBytes();
        request.files.add(
          http.MultipartFile.fromBytes(
            'attachments[]',
            bytes,
            filename: file.name,
          ),
        );
      }
    }

    final streamedResponse = await request.send().timeout(
      const Duration(seconds: 30),
    );
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode != 200 && response.statusCode != 201) {
      String message = response.body;
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          message = (decoded['error'] ?? decoded['message'] ?? response.body)
              .toString();
        }
      } catch (_) {}
      throw Exception('HTTP ${response.statusCode}: $message');
    }
  }
}
