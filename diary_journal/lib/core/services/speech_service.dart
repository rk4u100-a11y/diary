import 'package:speech_to_text/speech_to_text.dart' as speech;

class SpeechService {
  final speech.SpeechToText _speech = speech.SpeechToText();

  bool get isListening => _speech.isListening;

  Future<bool> start(
    void Function(String words) onWords,
  ) async {
    final available = await _speech.initialize();

    if (!available) {
      return false;
    }

    await _speech.listen(
      onResult: (result) {
        onWords(result.recognizedWords);
      },
    );

    return true;
  }

  Future<void> stop() {
    return _speech.stop();
  }
}