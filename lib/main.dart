import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

late List<CameraDescription> _cameras;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _cameras = await availableCameras();
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: VisualLensScreen(),
  ));
}

class VisualLensScreen extends StatefulWidget {
  const VisualLensScreen({super.key});

  @override
  State<VisualLensScreen> createState() => _VisualLensScreenState();
}

class _VisualLensScreenState extends State<VisualLensScreen> {
  CameraController? _controller;
  bool _isCameraReady = false;
  bool _isAnalyzing = false;
  String _analysisResult = "Tap 'Scan Object' to analyze what's in front of you.";

  static const String _apiKey = String.fromEnvironment('GEMINI_API_KEY');

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    if (_cameras.isEmpty) {
      setState(() => _analysisResult = "No camera detected on this device.");
      return;
    }
    final controller = CameraController(_cameras[0], ResolutionPreset.medium);
    await controller.initialize();
    if (!mounted) return;
    setState(() {
      _controller = controller;
      _isCameraReady = true;
    });
  }

  Future<void> _captureAndAnalyze() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _isAnalyzing) {
      return;
    }

    setState(() {
      _isAnalyzing = true;
      _analysisResult = "Analyzing object...";
    });

    try {
      final XFile imageFile = await controller.takePicture();
      final Uint8List imageBytes = await imageFile.readAsBytes();

      final model = GenerativeModel(
        model: 'gemini-3.8-flash',
        apiKey: _apiKey,
      );

      final prompt = TextPart(
        "Identify the main object or text in this image. Give clear details:\n"
        "1. Name / Title\n"
        "2. Category\n"
        "3. Key Features & Specifications\n"
        "4. Extracted Text (if any)\n"
        "5. Useful Facts or Context",
      );

      final response = await model.generateContent([
        Content.multi([prompt, DataPart('image/jpeg', imageBytes)])
      ]);

      if (!mounted) return;
      setState(() {
        _analysisResult = response.text ?? "No details could be extracted.";
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _analysisResult = "Error: $e");
    } finally {
      if (mounted) {
        setState(() => _isAnalyzing = false);
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AI Visual Lens')),
      body: Column(
        children: [
          Expanded(
            flex: 3,
            child: _isCameraReady && _controller != null
                ? CameraPreview(_controller!)
                : const Center(child: CircularProgressIndicator()),
          ),
          Expanded(
            flex: 2,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              color: Colors.grey.shade100,
              child: SingleChildScrollView(
                child: Text(
                  _analysisResult,
                  style: const TextStyle(fontSize: 15, height: 1.45),
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isAnalyzing ? null : _captureAndAnalyze,
        icon: const Icon(Icons.camera_alt),
        label: Text(_isAnalyzing ? "Scanning..." : "Scan Object"),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}
