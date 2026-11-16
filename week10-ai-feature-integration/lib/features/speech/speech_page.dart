import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../ai/ai_providers.dart';
import '../../core/failures.dart';

/// Layar speech-to-text: rekam ucapan, lalu ringkas dengan Gemini.
///
/// Pengenalan suara berjalan di perangkat (plugin `speech_to_text`); Gemini
/// hanya dipakai untuk merangkum transkrip, sehingga audio mentah tidak
/// dikirim ke server model.
class SpeechPage extends ConsumerStatefulWidget {
  const SpeechPage({super.key});

  @override
  ConsumerState<SpeechPage> createState() => _SpeechPageState();
}

class _SpeechPageState extends ConsumerState<SpeechPage> {
  final _speech = SpeechToText();
  final _transcriptController = TextEditingController();

  bool _available = false;
  bool _listening = false;
  bool _summarizing = false;
  String? _summary;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initSpeech();
  }

  @override
  void dispose() {
    _speech.cancel();
    _transcriptController.dispose();
    super.dispose();
  }

  Future<void> _initSpeech() async {
    try {
      final available = await _speech.initialize(
        onError: _onSpeechError,
        onStatus: _onSpeechStatus,
      );
      if (!mounted) return;
      setState(() {
        _available = available;
        if (!available) {
          _error =
              'Pengenalan suara tidak tersedia di perangkat ini. '
              'Coba di Android/iOS atau gunakan Chrome.';
        }
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = messageFor(error));
    }
  }

  void _onSpeechError(SpeechRecognitionError error) {
    if (!mounted) return;
    setState(() {
      _listening = false;
      _error = 'Gagal mendengar suara: ${error.errorMsg}';
    });
  }

  void _onSpeechStatus(String status) {
    if (!mounted) return;
    if (status == SpeechToText.doneStatus ||
        status == SpeechToText.notListeningStatus) {
      setState(() => _listening = false);
    }
  }

  Future<void> _toggleListening() async {
    if (_listening) {
      await _speech.stop();
      if (!mounted) return;
      setState(() => _listening = false);
      return;
    }
    setState(() => _error = null);
    await _speech.listen(
      onResult: (result) {
        if (!mounted) return;
        _transcriptController.text = result.recognizedWords;
        setState(() {});
      },
      listenOptions: SpeechListenOptions(
        localeId: 'id_ID',
        listenMode: ListenMode.dictation,
        partialResults: true,
        cancelOnError: true,
      ),
    );
    if (!mounted) return;
    setState(() => _listening = true);
  }

  Future<void> _summarize() async {
    final transcript = _transcriptController.text.trim();
    if (transcript.isEmpty) {
      setState(() => _error = 'Transkrip masih kosong. Rekam dulu.');
      return;
    }
    final service = ref.read(geminiServiceProvider);
    if (service == null) {
      setState(() => _error = const MissingApiKeyFailure().message);
      return;
    }
    setState(() {
      _summarizing = true;
      _error = null;
    });
    try {
      final summary = await service.summarize(transcript);
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _summarizing = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _summarizing = false;
        _error = messageFor(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Speech to Text')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Column(
              children: [
                IconButton.filled(
                  iconSize: 40,
                  padding: const EdgeInsets.all(20),
                  tooltip: _listening ? 'Berhenti' : 'Mulai merekam',
                  onPressed: _available ? _toggleListening : null,
                  icon: Icon(_listening ? Icons.stop : Icons.mic),
                ),
                const SizedBox(height: 8),
                Text(
                  _listening
                      ? 'Mendengarkan...'
                      : (_available
                            ? 'Tekan mikrofon untuk mulai'
                            : 'Menyiapkan mikrofon...'),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _transcriptController,
            minLines: 4,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: 'Transkrip',
              alignLabelWithHint: true,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _summarizing || _transcriptController.text.trim().isEmpty
                ? null
                : _summarize,
            icon: _summarizing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome),
            label: Text(
              _summarizing ? 'Merangkum...' : 'Ringkas dengan Gemini',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          if (_summary != null) ...[
            const SizedBox(height: 24),
            Text('Ringkasan', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(_summary!),
            ),
          ],
        ],
      ),
    );
  }
}
