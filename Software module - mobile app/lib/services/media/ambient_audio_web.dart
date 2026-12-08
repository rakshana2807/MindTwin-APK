import 'package:web/web.dart' as web;

web.AudioContext? _ctx;
web.OscillatorNode? _osc;
web.GainNode? _gain;

Future<void> startWebAmbient(String mode) async {
  if (mode == 'off') {
    await stopWebAmbient();
    return;
  }
  await stopWebAmbient();
  try {
    final ctx = web.AudioContext();
    final osc = ctx.createOscillator();
    final gain = ctx.createGain();
    osc.type = mode == 'rain' ? 'triangle' : 'sine';
    osc.frequency.value = mode == 'rain' ? 140.0 : 174.0;
    gain.gain.value = 0.04;
    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start();
    _ctx = ctx;
    _osc = osc;
    _gain = gain;
  } catch (_) {}
}

Future<void> setWebAmbientPaused(bool paused) async {
  try {
    if (_gain != null) {
      _gain!.gain.value = paused ? 0.0 : 0.04;
    }
  } catch (_) {}
}

Future<void> stopWebAmbient() async {
  try {
    _osc?.stop();
  } catch (_) {}
  try {
    _ctx?.close();
  } catch (_) {}
  _osc = null;
  _gain = null;
  _ctx = null;
}
