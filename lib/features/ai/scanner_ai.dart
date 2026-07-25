import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class Prediction {
  const Prediction({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.confidence,
    required this.label,
  });

  final double x;
  final double y;
  final double width;
  final double height;
  final double confidence;
  final String label;
}

class ScanResult {
  const ScanResult({
    required this.predictions,
  });

  final List<Prediction> predictions;

  int get dentCount => predictions.length;
}

class ScannerException implements Exception {
  const ScannerException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ScannerAI {
  static const String _project = 'pdr-scanner-ai-v2';
  static const String _version = '1';
  static const Duration _timeout = Duration(seconds: 45);

  static Future<ScanResult> scan(File image, String apiKey) async {
    if (apiKey.trim().isEmpty) {
      throw const ScannerException('RoboFlow API Key دانەنراوە.');
    }

    if (!await image.exists()) {
      throw const ScannerException('فایلی وێنەکە نەدۆزرایەوە.');
    }

    final uri = Uri.https(
      'detect.roboflow.com',
      '/$_project/$_version',
      <String, String>{'api_key': apiKey.trim()},
    );

    try {
      final request = http.MultipartRequest('POST', uri)
        ..files.add(await http.MultipartFile.fromPath('file', image.path));

      final streamedResponse = await request.send().timeout(_timeout);
      final body = await streamedResponse.stream.bytesToString();

      if (streamedResponse.statusCode < 200 ||
          streamedResponse.statusCode >= 300) {
        throw ScannerException(
          _readApiError(body) ??
              'RoboFlow هەڵەی ${streamedResponse.statusCode} گەڕاندەوە.',
        );
      }

      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw const ScannerException('وەڵامی RoboFlow دروست نییە.');
      }

      final rawPredictions = decoded['predictions'];
      if (rawPredictions == null) {
        return const ScanResult(predictions: <Prediction>[]);
      }
      if (rawPredictions is! List) {
        throw const ScannerException('لیستی دۆزینەوەکان دروست نییە.');
      }

      final predictions = <Prediction>[];
      for (final item in rawPredictions) {
        if (item is! Map) continue;

        final x = _toDouble(item['x']);
        final y = _toDouble(item['y']);
        final width = _toDouble(item['width']);
        final height = _toDouble(item['height']);
        final confidence = _toDouble(item['confidence']);

        if (x == null ||
            y == null ||
            width == null ||
            height == null ||
            confidence == null ||
            width <= 0 ||
            height <= 0) {
          continue;
        }

        predictions.add(
          Prediction(
            x: x,
            y: y,
            width: width,
            height: height,
            confidence: confidence.clamp(0, 1).toDouble(),
            label: (item['class'] ?? 'dent').toString(),
          ),
        );
      }

      return ScanResult(predictions: predictions);
    } on ScannerException {
      rethrow;
    } on SocketException {
      throw const ScannerException(
        'پەیوەندی ئینتەرنێت نییە یان RoboFlow بەردەست نییە.',
      );
    } on HttpException {
      throw const ScannerException('هەڵەی پەیوەندی بە RoboFlow ڕوویدا.');
    } on FormatException {
      throw const ScannerException('وەڵامی RoboFlow نەتوانرا بخوێنرێتەوە.');
    } on TimeoutException {
      throw const ScannerException(
        'کاتی سکانکردن تەواو بوو. تکایە دووبارە هەوڵ بدە.',
      );
    } catch (error) {
      throw ScannerException('سکانکردن سەرکەوتوو نەبوو: $error');
    }
  }

  static double? _toDouble(Object? value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  static String? _readApiError(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final message = decoded['message'] ?? decoded['error'];
        if (message != null && message.toString().trim().isNotEmpty) {
          return message.toString();
        }
      }
    } catch (_) {
      // Ignore invalid error bodies and use the status-code message.
    }
    return null;
  }
}
