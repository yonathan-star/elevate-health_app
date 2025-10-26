import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:elevate_health_app/services/image_classifier.dart';
import 'package:elevate_health_app/services/classifier_config.dart';
import 'package:flutter/foundation.dart';

/// Remote classifier that posts an image to the Hugging Face Inference API.
/// It requires HF_API_KEY and HF_MODEL to be set in `classifier_config.dart`.
class RemoteImageClassifier implements ImageClassifier {
  final DemoImageClassifier _fallback = DemoImageClassifier();
  bool _loaded = false;
  // In-memory cache: hash -> labels
  final Map<String, List<ImageLabel>> _cache = {};

  @override
  Future<void> load() async {
    _loaded = true;
  }

  @override
  Future<List<ImageLabel>> classifyFromBytes(
    List<int> bytes, {
    String? model,
  }) async {
    if (!_loaded) await load();

    // If no HF config is provided (empty), fall back to demo classifier
    if (hfApiKey.isEmpty || hfModel.isEmpty) {
      return _fallback.classifyFromBytes(bytes);
    }

    // Compute cache key (SHA256) to avoid duplicate uploads
    final digest = sha256.convert(bytes);
    final cacheKey = digest.toString();
    if (_cache.containsKey(cacheKey)) return _cache[cacheKey]!;

    // If a proxy URL is configured, upload as multipart/form-data to the proxy.
    if (classifierProxyUrl != null) {
      final proxyBase = classifierProxyUrl!.replaceAll(RegExp(r'\/\$'), '');
      final proxyUrl = model != null
          ? Uri.parse('$proxyBase/classify?model=$model')
          : Uri.parse('$proxyBase/classify');
      final req = http.MultipartRequest('POST', proxyUrl);
      if (proxyAuthToken != null) {
        req.headers['x-proxy-token'] = proxyAuthToken!;
      }
      req.files.add(
        http.MultipartFile.fromBytes(
          'image',
          Uint8List.fromList(bytes),
          filename: 'upload.jpg',
        ),
      );

      int attempt = 0;
      while (true) {
        attempt++;
        try {
          final streamed = await req.send();
          final resp = await http.Response.fromStream(streamed);
          if (resp.statusCode == 200) {
            final List<dynamic> j = json.decode(resp.body) as List<dynamic>;
            final out = <ImageLabel>[];
            for (final e in j.take(5)) {
              final label = e['label']?.toString() ?? 'unknown';
              final score = (e['score'] is num) ? (e['score'] as num).toDouble() : 0.0;
              out.add(ImageLabel(label, score));
            }
            _cache[cacheKey] = out;
            return out;
          } else {
            debugPrint('Proxy returned status ${resp.statusCode}');
          }
        } catch (e) {
          debugPrint('Proxy request failed: $e');
        }
        if (attempt >= 3) return _fallback.classifyFromBytes(bytes);
        await Future.delayed(Duration(milliseconds: 200 * (1 << (attempt - 1))));
      }
    }

    // Direct HF call: implement retry + cache as well
    final url = Uri.parse('https://api-inference.huggingface.co/models/$hfModel');
    final headers = {
      'Authorization': 'Bearer $hfApiKey',
      'Content-Type': 'application/octet-stream',
    };

    int attempt = 0;
    while (true) {
      attempt++;
      try {
        final resp = await http.post(
          url,
          headers: headers,
          body: Uint8List.fromList(bytes),
        );
        if (resp.statusCode == 200) {
          final List<dynamic> j = json.decode(resp.body) as List<dynamic>;
          final out = <ImageLabel>[];
          for (final e in j.take(5)) {
            final label = e['label']?.toString() ?? 'unknown';
            final score = (e['score'] is num) ? (e['score'] as num).toDouble() : 0.0;
            out.add(ImageLabel(label, score));
          }
          _cache[cacheKey] = out;
          return out;
        } else {
          debugPrint('HF returned status ${resp.statusCode}');
        }
      } catch (e) {
        debugPrint('HF request failed: $e');
      }

      if (attempt >= 3) return _fallback.classifyFromBytes(bytes);
      await Future.delayed(Duration(milliseconds: 200 * (1 << (attempt - 1))));
    }
  }
}
