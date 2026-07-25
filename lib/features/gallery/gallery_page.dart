import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../ai/scanner_ai.dart';
import '../reports/report_page.dart';

class GalleryPage extends StatefulWidget {
  const GalleryPage({super.key});

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  final ImagePicker _picker = ImagePicker();

  File? _image;
  String? _errorMessage;
  bool _isPicking = false;
  bool _isScanning = false;

  static const String _roboflowApiKey = String.fromEnvironment(
    'ROBOFLOW_API_KEY',
  );

  Future<void> _pickImage() async {
    if (_isPicking || _isScanning) return;

    try {
      setState(() {
        _isPicking = true;
        _errorMessage = null;
      });

      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 95,
      );

      if (!mounted || picked == null) return;

      setState(() {
        _image = File(picked.path);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'نەتوانرا وێنە هەڵبژێردرێت:\n$error';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isPicking = false;
        });
      }
    }
  }

  Future<Size> _readImageSize(File file) async {
    final bytes = await file.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      final size = Size(
        frame.image.width.toDouble(),
        frame.image.height.toDouble(),
      );
      frame.image.dispose();
      return size;
    } finally {
      codec.dispose();
    }
  }

  Future<void> _scanImage() async {
    final image = _image;
    if (image == null || _isScanning) return;

    if (_roboflowApiKey.trim().isEmpty) {
      setState(() {
        _errorMessage =
            'RoboFlow API Key دانەنراوە. پڕۆژەکە بە --dart-define دروست بکە.';
      });
      return;
    }

    try {
      setState(() {
        _isScanning = true;
        _errorMessage = null;
      });

      final imageSize = await _readImageSize(image);
      final result = await ScannerAI.scan(image, _roboflowApiKey);

      if (!mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ReportPage(
            imagePath: image.path,
            result: result,
            imageWidth: imageSize.width,
            imageHeight: imageSize.height,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isScanning = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;

    return Scaffold(
      backgroundColor: const Color(0xFF050B18),
      appBar: AppBar(
        backgroundColor: const Color(0xFF050B18),
        foregroundColor: Colors.white,
        title: const Text('Gallery Scan'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFF111827),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.blueAccent),
                  ),
                  child: image == null
                      ? const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.photo_library_outlined,
                                color: Colors.white54,
                                size: 70,
                              ),
                              SizedBox(height: 16),
                              Text(
                                'هیچ وێنەیەک هەڵنەبژێردراوە',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 18,
                                ),
                              ),
                            ],
                          ),
                        )
                      : Image.file(
                          image,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Center(
                            child: Text(
                              'وێنەکە ناتوانرێت پیشان بدرێت.',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                        ),
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.redAccent),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 56,
                      child: OutlinedButton.icon(
                        onPressed: _isPicking || _isScanning ? null : _pickImage,
                        icon: _isPicking
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.photo_library),
                        label: const Text('وێنە هەڵبژێرە'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 56,
                      child: ElevatedButton.icon(
                        onPressed: image == null || _isScanning ? null : _scanImage,
                        icon: _isScanning
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.auto_awesome),
                        label: Text(_isScanning ? 'سکان دەکرێت...' : 'AI Scan'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
