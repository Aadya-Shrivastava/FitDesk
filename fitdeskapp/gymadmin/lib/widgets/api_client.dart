import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'package:gymadmin/widgets/routes/page_constants.dart';
import 'package:gymadmin/widgets/session.dart';

/// Error with a message that is safe to show to the user.
class ApiException implements Exception {
  /// Null when no answer came back (offline, timeout).
  final int? statusCode;
  final String message;

  /// Machine-readable code such as "too_far". For logic only, never shown.
  final String? reason;
  final bool isTimeout;
  ApiException(this.message, {this.statusCode, this.reason, this.isTimeout = false});

  /// The request may or may not have reached the server: safe to offer a retry.
  bool get isTemporary =>
      statusCode == null || statusCode == 429 || statusCode! >= 500;

  @override
  String toString() => message;
}

/// Base URL, auth header, timeouts and readable messages for HTTP, network and
/// parsing failures. New screens use this; the older ones call `http` directly.
class Api {
  Api._();

  static const String host = 'https://fitdesk.theapexinnovation.com';
  static const String base = '$host/api/v1';
  static const Duration _timeout = Duration(seconds: 20);
  static const Duration _uploadTimeout = Duration(seconds: 90);

  /// Replaced by a fake in tests.
  static http.Client client = http.Client();

  /// Set to true to see raw errors in a snackbar while developing.
  static bool debugErrors = false;

  static Future<Map<String, String>> authHeaders() async {
    final token = await Session.token();
    return {
      'Accept': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static Future<Map<String, String>> _headers() async =>
      {...await authHeaders(), 'Content-Type': 'application/json'};

  static Future<dynamic> get(String path) async {
    final uri = Uri.parse('$base$path');
    return _json(
        path,
        await _send(path, 'GET', uri, null,
            () async => client.get(uri, headers: await _headers())));
  }

  /// [sessionCall] is for login and logout, where a 401 is an ordinary answer
  /// and must not send the user back to the login screen.
  static Future<dynamic> post(String path, Map<String, dynamic> body,
      {bool sessionCall = false, Duration timeout = _timeout}) async {
    final uri = Uri.parse('$base$path');
    return _json(
        path,
        await _send(
          path,
          'POST',
          uri,
          body,
          () async => client.post(uri,
              headers: await _headers(), body: json.encode(body)),
          sessionCall: sessionCall,
          timeout: timeout,
        ));
  }

  static Future<dynamic> put(String path, Map<String, dynamic> body) async {
    final uri = Uri.parse('$base$path');
    return _json(
        path,
        await _send(
            path,
            'PUT',
            uri,
            body,
            () async => client.put(uri,
                headers: await _headers(), body: json.encode(body))));
  }

  static Future<dynamic> delete(String path) async {
    final uri = Uri.parse('$base$path');
    return _json(
        path,
        await _send(path, 'DELETE', uri, null,
            () async => client.delete(uri, headers: await _headers())));
  }

  /// Multipart upload of one JPEG plus text fields.
  static Future<dynamic> uploadJpeg(
      String path, String field, List<int> bytes, Map<String, String> fields) async {
    final uri = Uri.parse('$base$path');
    return _json(
        path,
        await _send(path, 'POST', uri, fields, () async {
          final req = http.MultipartRequest('POST', uri)
            ..headers.addAll(await authHeaders())
            ..fields.addAll(fields)
            ..files.add(http.MultipartFile.fromBytes(field, bytes,
                filename: '$field.jpg', contentType: MediaType('image', 'jpeg')));
          return http.Response.fromStream(await client.send(req));
        }, timeout: _uploadTimeout));
  }

  /// Downloads a file that needs the Authorization header.
  static Future<Uint8List> download(String path) async {
    final uri = Uri.parse('$base$path');
    final res = await _send(
        path,
        'GET',
        uri,
        null,
        () async => client.get(uri,
            headers: {...await authHeaders(), 'Accept': 'application/pdf, application/json'}),
        timeout: _uploadTimeout);
    return res.bodyBytes;
  }

  static dynamic _json(String path, http.Response res) {
    if (res.body.trim().isEmpty) return <String, dynamic>{};
    final dynamic body;
    try {
      body = json.decode(res.body);
    } on FormatException {
      _debug(path, 'Invalid JSON (HTTP ${res.statusCode}): ${res.body}');
      throw ApiException('Unexpected response from the server.',
          statusCode: res.statusCode);
    }
    if (body is Map && body['success'] == false) {
      throw ApiException(_serverMessage(res.body) ?? 'Request failed.',
          statusCode: res.statusCode, reason: _reason(res.body));
    }
    return body;
  }

  static Future<http.Response> _send(String path, String method, Uri uri,
      Map<String, dynamic>? body, Future<http.Response> Function() call,
      {Duration timeout = _timeout, bool sessionCall = false}) async {
    final watch = Stopwatch()..start();
    final http.Response res;
    try {
      res = await call().timeout(timeout);
    } on SocketException catch (e) {
      logHttp(method, uri, body: body, error: e, elapsed: watch.elapsed);
      throw ApiException('No internet connection. Check your network and try again.');
    } on TimeoutException catch (e) {
      logHttp(method, uri, body: body, error: e, elapsed: watch.elapsed);
      throw ApiException('The server is taking too long to respond. Please try again.',
          isTimeout: true);
    } on http.ClientException catch (e) {
      logHttp(method, uri, body: body, error: e, elapsed: watch.elapsed);
      throw ApiException('Could not reach the server. Please try again.');
    }
    logHttp(method, uri, body: body, response: res, elapsed: watch.elapsed);

    if (res.statusCode >= 200 && res.statusCode < 300) return res;

    _debug(path, 'HTTP ${res.statusCode}: ${res.body}');
    // Only the API's own failures; a framework error page is not for users.
    final own = res.statusCode < 500 || _isApiFailure(res.body);
    final serverMsg = own ? _serverMessage(res.body) : null;
    final reason = _reason(res.body);

    switch (res.statusCode) {
      case 401:
        if (sessionCall) {
          throw ApiException(serverMsg ?? 'Invalid email or password.',
              statusCode: 401, reason: reason);
        }
        _sessionExpired();
        throw ApiException('Your session has expired. Please log in again.',
            statusCode: 401);
      case 403:
        throw ApiException(
            serverMsg ??
                'This account may not use this.',
            statusCode: 403,
            reason: reason);
      case 404:
        throw ApiException(serverMsg ?? 'Nothing found.',
            statusCode: 404, reason: reason);
      case 422:
        throw ApiException(serverMsg ?? 'Some details are invalid.',
            statusCode: 422, reason: reason);
      case 429:
        throw ApiException('Too many requests. Please wait a minute and try again.',
            statusCode: 429, reason: reason);
      default:
        if (res.statusCode >= 500) {
          throw ApiException(serverMsg ?? 'Server error. Please try again in a moment.',
              statusCode: res.statusCode, reason: reason);
        }
        throw ApiException(serverMsg ?? 'Request failed (${res.statusCode}).',
            statusCode: res.statusCode, reason: reason);
    }
  }

  static bool _isApiFailure(String body) {
    try {
      return (json.decode(body) as Map)['success'] == false;
    } catch (_) {
      return false;
    }
  }

  static String? _reason(String body) {
    try {
      final m = json.decode(body);
      return m is Map ? m['reason']?.toString() : null;
    } catch (_) {
      return null;
    }
  }

  static String? _serverMessage(String body) {
    try {
      final m = json.decode(body);
      if (m is Map) {
        final errors = m['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final first = errors.values.first;
          if (first is List && first.isNotEmpty) return first.first.toString();
          return first.toString();
        }
        if (m['message'] != null && m['message'].toString().isNotEmpty) {
          return m['message'].toString();
        }
      }
    } catch (_) {}
    return null;
  }

  static bool _redirecting = false;
  static Future<void> _sessionExpired() async {
    if (_redirecting || Get.currentRoute == RouteName.signin) return;
    _redirecting = true;
    try {
      await Session.clear();
      Get.offAllNamed(RouteName.signin);
    } finally {
      _redirecting = false;
    }
  }

  /// Message to show on screen for any caught error.
  static String message(Object e) {
    if (e is ApiException) return e.message;
    if (e is TimeoutException) {
      return 'The server is taking too long to respond. Please try again.';
    }
    return 'Something went wrong while loading. Please try again.';
  }

  /// Runs [action]; null when it worked, otherwise the message to show.
  static Future<String?> attempt(String where, Future<void> Function() action) async {
    try {
      await action();
      return null;
    } catch (e) {
      report(where, e);
      return message(e);
    }
  }

  /// Logs an unexpected error (e.g. a parsing bug) while testing.
  static void report(String where, Object e) {
    if (e is ApiException) return; // already shown by _debug
    _debug(where, e.toString());
  }

  /// Prints every request + response to the debug console (debug builds only).
  static void logHttp(String method, Uri uri,
      {Map<String, dynamic>? body,
      http.Response? response,
      Object? error,
      Duration? elapsed}) {
    if (!kDebugMode) return;
    String pretty(Object? v) {
      try {
        return const JsonEncoder.withIndent('  ')
            .convert(v);
      } catch (_) {
        return v.toString();
      }
    }

    const secrets = ['password', 'token', 'signature'];
    dynamic redact(dynamic v) {
      if (v is List) return v.map(redact).toList();
      if (v is! Map) return v;
      return {
        for (final e in v.entries)
          e.key.toString(): secrets.any(e.key.toString().toLowerCase().contains)
              ? '******'
              : redact(e.value)
      };
    }

    String safeResponse(http.Response r) {
      try {
        return pretty(redact(json.decode(r.body)));
      } catch (_) {
        return '${r.bodyBytes.length} bytes, not JSON';
      }
    }

    final safeBody = redact(body);
    final ms = elapsed == null ? '' : ' (${elapsed.inMilliseconds} ms)';
    final out = StringBuffer('┌── $method $uri\n');
    if (safeBody != null) out.write('│ Request: ${pretty(safeBody)}\n');
    if (response != null) {
      out.write('│ Status: ${response.statusCode}$ms\n');
      out.write('│ Response: ${safeResponse(response)}\n');
    }
    if (error != null) out.write('│ Error: $error$ms\n');
    out.write('└──────────');
    // developer.log isn't cut off like print() for long JSON bodies.
    developer.log(out.toString(), name: 'API');
  }

  static void _debug(String where, String text) {
    if (!debugErrors) return;
    Get.snackbar(where, text,
        duration: const Duration(seconds: 6),
        snackPosition: SnackPosition.BOTTOM);
  }

  /// Turns a relative storage path from the API into a full URL.
  static String fileUrl(String? raw) {
    final v = (raw ?? '').trim();
    if (v.isEmpty) return '';
    if (v.startsWith('http')) return v;
    return v.startsWith('/') ? '$host$v' : '$host/$v';
  }

  /// Finds the list in responses shaped like {data: {key: [...]}},
  /// {data: [...]}, {data: {data: [...]}} (paginated) or a bare list.
  static List<Map<String, dynamic>> findList(dynamic body, List<String> keys) {
    List<dynamic>? pick(dynamic node) {
      if (node is List) return node;
      if (node is Map) {
        for (final k in keys) {
          final v = node[k];
          if (v is List) return v;
          if (v is Map && v['data'] is List) return v['data'];
        }
        if (node['data'] is List) return node['data'];
      }
      return null;
    }

    final data = body is Map ? body['data'] : null;
    final list = pick(data) ?? pick(data is Map ? data['data'] : null) ?? pick(body) ?? const [];
    return list
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
}
