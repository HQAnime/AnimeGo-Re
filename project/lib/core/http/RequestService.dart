import 'dart:async';
import 'dart:convert';

import 'package:animego/core/http/CookieStore.dart';
import 'package:http/http.dart' as http;

/// A small HTTP wrapper that sends the stored Cloudflare cookie and user agent
/// with every request, and flags blocked responses.
class RequestService {
  RequestService({
    required this.sourceId,
    required this.baseUrl,
    this.extraHeaders = const {},
    this.timeout = const Duration(seconds: 20),
    http.Client? client,
  }) : _client = client ?? http.Client();

  /// The source this service belongs to, used to look up its cookie.
  final String sourceId;

  /// Base URL used to resolve relative paths and as the referer.
  final String baseUrl;

  /// Source specific headers (e.g. `x-requested-with`).
  final Map<String, String> extraHeaders;

  final Duration timeout;

  /// Injectable so tests can stub responses without touching the network.
  final http.Client _client;

  Future<Map<String, String>> _headers(Map<String, String>? headers) async {
    final cookie = await CookieStore().cookieFor(sourceId);
    final userAgent = await CookieStore().userAgentFor(sourceId);
    return <String, String>{
      'user-agent': userAgent,
      if (cookie.isNotEmpty) 'cookie': cookie,
      'accept':
          'text/html,application/xhtml+xml,application/json;q=0.9,*/*;q=0.8',
      'accept-language': 'en-US,en;q=0.9',
      'referer': baseUrl,
      ...extraHeaders,
      ...?headers,
    };
  }

  String resolve(String path) {
    if (path.startsWith('http')) return path;
    final base = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    final clean = path.startsWith('/') ? path.substring(1) : path;
    return '$base$clean';
  }

  Future<http.Response?> get(
    String path, {
    Map<String, String>? headers,
  }) async {
    try {
      return await _client
          .get(Uri.parse(resolve(path)), headers: await _headers(headers))
          .timeout(timeout);
    } catch (e) {
      print('RequestService.get $path failed: $e');
      return null;
    }
  }

  Future<http.Response?> post(
    String path, {
    Map<String, String>? headers,
    Object? body,
    Encoding? encoding,
  }) async {
    try {
      return await _client
          .post(
            Uri.parse(resolve(path)),
            headers: await _headers(headers),
            body: body,
            encoding: encoding,
          )
          .timeout(timeout);
    } catch (e) {
      print('RequestService.post $path failed: $e');
      return null;
    }
  }

  /// Whether the response looks like a Cloudflare / anti-bot block.
  static bool isBlocked(http.Response? response) {
    if (response == null) return false;
    const blocked = [401, 403, 429, 503];
    return blocked.contains(response.statusCode);
  }

  /// Whether the response is a successful HTML/JSON response.
  static bool isOk(http.Response? response) =>
      response != null && response.statusCode == 200;
}
