import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';

import '../helpers/breakpoints.dart';
import '../services/image_processor.dart';
import '../services/storage_service.dart';

/// Tela de threshold com slider em tempo real.
///
/// Estratégia de performance:
///   1. Calcula o mapa de magnitudes Sobel UMA vez ao entrar na tela.
///   2. A cada mudança do slider, só re-aplica o threshold em cima do mapa.
///   3. Debounce de 50ms pra evitar flood durante o arrasto.
class ThresholdScreen extends StatefulWidget {
  final Uint8List originalBytes;
  const ThresholdScreen({super.key, required this.originalBytes});

  @override
  State<ThresholdScreen> createState() => _ThresholdScreenState();
}

class _ThresholdScreenState extends State<ThresholdScreen> {
  SobelMagnitudes? _magnitudes;
  Uint8List? _thresholdedBytes;
  bool _loading = true;
  double _threshold = 100;
  Timer? _debounce;
  bool _isProcessingThreshold = false;

  @override
  void initState() {
    super.initState();
    _loadMagnitudes();
  }

  Future<void> _loadMagnitudes() async {
    try {
      final mags = await ImageProcessor.computeSobelMagnitudes(
        widget.originalBytes,
      );
      if (!mounted) return;
      setState(() {
        _magnitudes = mags;
        _loading = false;
      });
      await _applyThreshold(_threshold.toInt());
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao preparar threshold: $e')),
      );
    }
  }

  Future<void> _applyThreshold(int threshold) async {
    final mags = _magnitudes;
    if (mags == null || _isProcessingThreshold) return;
    _isProcessingThreshold = true;
    try {
      final bytes = await ImageProcessor.applyThresholdToMagnitudes(
        SobelMagnitudesThresholdArgs(mags, threshold),
      );
      if (!mounted) return;
      setState(() => _thresholdedBytes = bytes);
    } finally {
      _isProcessingThreshold = false;
    }
  }

  void _onSliderChanged(double value) {
    setState(() => _threshold = value);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 50), () {
      _applyThreshold(value.toInt());
    });
  }

  Future<void> _save() async {
    final bytes = _thresholdedBytes;
    if (bytes == null) return;
    try {
      final path = await StorageService.saveProcessedImage(
        bytes,
        tag: 'threshold_${_threshold.toInt()}',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Salvo em: $path')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro: $e')),
      );
    }
  }

  String _hintForThreshold(int t) {
    if (t < 60) return 'Threshold baixo: detecta muitas bordas, inclusive ruído.';
    if (t < 130) return 'Threshold médio: bom equilíbrio entre detalhe e limpeza.';
    return 'Threshold alto: só as bordas mais fortes aparecem.';
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Threshold em tempo real'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save_alt),
            onPressed: _thresholdedBytes == null ? null : _save,
          ),
        ],
      ),
      body: _loading
          ? const _Loading()
          : SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: Breakpoints.maxContentWidth(context),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 700;
                      final imageWidget = _ImageView(
                        bytes: _thresholdedBytes,
                      );
                      final controlsWidget = _Controls(
                        threshold: _threshold,
                        onChanged: _onSliderChanged,
                        hint: _hintForThreshold(_threshold.toInt()),
                      );

                      if (wide) {
                        return Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(flex: 5, child: imageWidget),
                              const SizedBox(width: 16),
                              Expanded(flex: 4, child: controlsWidget),
                            ],
                          ),
                        );
                      }

                      return Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Expanded(child: imageWidget),
                            const SizedBox(height: 16),
                            controlsWidget,
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
    );
  }
}

// ============================================================
//  Widgets auxiliares
// ============================================================

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 12),
          Text('Calculando mapa de bordas...'),
        ],
      ),
    );
  }
}

class _ImageView extends StatelessWidget {
  final Uint8List? bytes;
  const _ImageView({required this.bytes});

  @override
  Widget build(BuildContext context) {
    if (bytes == null) {
      return const Center(child: Text('Aguardando...'));
    }
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      padding: const EdgeInsets.all(8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.memory(
          bytes!,
          fit: BoxFit.contain,
          gaplessPlayback: true,
        ),
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  final double threshold;
  final ValueChanged<double> onChanged;
  final String hint;

  const _Controls({
    required this.threshold,
    required this.onChanged,
    required this.hint,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Text(
              'Valor do threshold: ',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
            Text(
              threshold.toInt().toString(),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: primary,
                fontSize: 16,
              ),
            ),
          ],
        ),
        Slider(
          value: threshold,
          min: 0,
          max: 255,
          divisions: 255,
          label: threshold.toInt().toString(),
          onChanged: onChanged,
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('0', style: TextStyle(color: Colors.black54, fontSize: 12)),
            Text('255', style: TextStyle(color: Colors.black54, fontSize: 12)),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: primary.withOpacity(0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: primary.withOpacity(0.2)),
          ),
          child: Text(hint, style: const TextStyle(fontSize: 13)),
        ),
      ],
    );
  }
}
