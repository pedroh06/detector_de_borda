import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../helpers/breakpoints.dart';
import '../models/capture_data.dart';
import '../services/image_processor.dart';
import '../services/storage_service.dart';
import 'threshold_screen.dart';

enum _ViewMode { original, grayscale, edges }

class ResultScreen extends StatefulWidget {
  final CaptureData capture;
  const ResultScreen({super.key, required this.capture});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  _ViewMode _mode = _ViewMode.original;

  Uint8List? _grayscaleBytes;
  Uint8List? _edgesBytes;
  bool _processing = true;
  String? _processingError;

  Duration? _grayDuration;
  Duration? _edgeDuration;
  static const int _edgeThreshold = 100;

  @override
  void initState() {
    super.initState();
    _runProcessing();
  }

  Future<void> _runProcessing() async {
    try {
      final t1 = DateTime.now();
      final gray =
          await ImageProcessor.toGrayscale(widget.capture.originalBytes);
      final t2 = DateTime.now();

      final edges = await ImageProcessor.detectEdges(
        widget.capture.originalBytes,
        threshold: _edgeThreshold,
      );
      final t3 = DateTime.now();

      if (!mounted) return;
      setState(() {
        _grayscaleBytes = gray;
        _edgesBytes = edges;
        _grayDuration = t2.difference(t1);
        _edgeDuration = t3.difference(t2);
        _processing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _processingError = e.toString();
        _processing = false;
      });
    }
  }

  Uint8List? get _currentBytes {
    switch (_mode) {
      case _ViewMode.original:
        return widget.capture.originalBytes;
      case _ViewMode.grayscale:
        return _grayscaleBytes;
      case _ViewMode.edges:
        return _edgesBytes;
    }
  }

  String get _currentTag {
    switch (_mode) {
      case _ViewMode.original:
        return 'original';
      case _ViewMode.grayscale:
        return 'cinza';
      case _ViewMode.edges:
        return 'bordas';
    }
  }

  Future<void> _saveCurrent() async {
    final bytes = _currentBytes;
    if (bytes == null) return;
    try {
      final path = await StorageService.saveProcessedImage(
        bytes,
        tag: _currentTag,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imagem salva em: $path')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao salvar: $e')),
      );
    }
  }

  String _formatLocation() {
    final cap = widget.capture;
    if (cap.hasLocation) {
      return '${cap.latitude!.toStringAsFixed(5)}, '
          '${cap.longitude!.toStringAsFixed(5)}';
    }
    return cap.locationError ?? 'Localização indisponível';
  }

  String _processingInfo() {
    switch (_mode) {
      case _ViewMode.original:
        return 'Imagem original capturada pela câmera. Sem processamento aplicado.';
      case _ViewMode.grayscale:
        return 'Conversão para tons de cinza pela fórmula de luminância '
            'ITU-R BT.601: Y = 0.299·R + 0.587·G + 0.114·B.';
      case _ViewMode.edges:
        return 'Detecção de bordas pelo operador de Sobel '
            '(kernels Gx e Gy de 3×3). '
            'Magnitude = √(Gx² + Gy²). Threshold = $_edgeThreshold.';
    }
  }

  String _modeTitle(_ViewMode m) {
    switch (m) {
      case _ViewMode.original:
        return 'Imagem original';
      case _ViewMode.grayscale:
        return 'Tons de cinza';
      case _ViewMode.edges:
        return 'Bordas detectadas';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Resultado'),
        actions: [
          IconButton(
            tooltip: 'Threshold em tempo real',
            icon: const Icon(Icons.tune),
            onPressed: _processing
                ? null
                : () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ThresholdScreen(
                          originalBytes: widget.capture.originalBytes,
                        ),
                      ),
                    );
                  },
          ),
        ],
      ),
      body: _processing
          ? const _ProcessingView()
          : _processingError != null
              ? _ErrorView(error: _processingError!)
              : SafeArea(
                  child: Column(
                    children: [
                      Expanded(child: _buildBody(context)),
                      _ViewSelector(
                        current: _mode,
                        onChanged: (m) => setState(() => _mode = m),
                      ),
                    ],
                  ),
                ),
    );
  }

  /// Layout adaptativo: mobile = coluna; tablet/landscape = duas colunas.
  Widget _buildBody(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 700;
        final image = _ImageDisplay(
          bytes: _currentBytes!,
          title: _modeTitle(_mode),
        );
        final info = _InfoPanel(
          mode: _mode,
          modeTitle: _modeTitle(_mode),
          processingInfo: _processingInfo(),
          capture: widget.capture,
          formattedLocation: _formatLocation(),
          grayDuration: _grayDuration,
          edgeDuration: _edgeDuration,
          onSave: _saveCurrent,
        );

        if (wide) {
          // Tablet ou landscape: imagem à esquerda, info à direita
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Breakpoints.maxContentWidth(context),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: image),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 4,
                      child: SingleChildScrollView(child: info),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        // Mobile: tudo em coluna
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Breakpoints.maxContentWidth(context),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  image,
                  const SizedBox(height: 16),
                  info,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ============================================================
//  Widgets auxiliares
// ============================================================

class _ImageDisplay extends StatelessWidget {
  final Uint8List bytes;
  final String title;
  const _ImageDisplay({required this.bytes, required this.title});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            bytes,
            fit: BoxFit.contain,
            gaplessPlayback: true,
          ),
        ),
      ],
    );
  }
}

class _InfoPanel extends StatelessWidget {
  final _ViewMode mode;
  final String modeTitle;
  final String processingInfo;
  final CaptureData capture;
  final String formattedLocation;
  final Duration? grayDuration;
  final Duration? edgeDuration;
  final VoidCallback onSave;

  const _InfoPanel({
    required this.mode,
    required this.modeTitle,
    required this.processingInfo,
    required this.capture,
    required this.formattedLocation,
    required this.grayDuration,
    required this.edgeDuration,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('dd/MM/yyyy HH:mm:ss');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InfoCard(
          title: 'Informações da captura',
          rows: [
            ('Data/hora', dateFmt.format(capture.capturedAt)),
            ('Localização', formattedLocation),
          ],
        ),
        const SizedBox(height: 12),
        _InfoCard(
          title: 'Processamento',
          rows: [
            ('Visualização', modeTitle),
            ('Descrição', processingInfo),
            if (mode == _ViewMode.grayscale && grayDuration != null)
              ('Tempo', '${grayDuration!.inMilliseconds} ms'),
            if (mode == _ViewMode.edges && edgeDuration != null)
              ('Tempo', '${edgeDuration!.inMilliseconds} ms'),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          icon: const Icon(Icons.save_alt),
          label: const Text('Salvar imagem atual'),
          onPressed: onSave,
        ),
      ],
    );
  }
}

class _ProcessingView extends StatelessWidget {
  const _ProcessingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Processando imagem...'),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String error;
  const _ErrorView({required this.error});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 12),
            const Text(
              'Falha no processamento',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(error, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final String title;
  final List<(String, String)> rows;
  const _InfoCard({required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          ...rows.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(
                      r.$1,
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      r.$2,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewSelector extends StatelessWidget {
  final _ViewMode current;
  final ValueChanged<_ViewMode> onChanged;
  const _ViewSelector({required this.current, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            _ViewButton(
              icon: Icons.image,
              label: 'Original',
              active: current == _ViewMode.original,
              onTap: () => onChanged(_ViewMode.original),
            ),
            _ViewButton(
              icon: Icons.filter_b_and_w,
              label: 'Cinza',
              active: current == _ViewMode.grayscale,
              onTap: () => onChanged(_ViewMode.grayscale),
            ),
            _ViewButton(
              icon: Icons.crop_square,
              label: 'Bordas',
              active: current == _ViewMode.edges,
              onTap: () => onChanged(_ViewMode.edges),
            ),
          ],
        ),
      ),
    );
  }
}

class _ViewButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ViewButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final color = active ? primary : Colors.black45;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? primary.withOpacity(0.1) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontWeight: active ? FontWeight.bold : FontWeight.normal,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
