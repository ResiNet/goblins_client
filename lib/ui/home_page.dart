import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import '../qr/qr_scan_page.dart';
import '../transport/game_transport.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.controller});
  final GameController controller;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _name.text = widget.controller.lastUsername ?? ''; // recuerda tu último nombre
  }

  Future<void> _run(Future<String?> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await action();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
  }

  /// El escáner solo existe en Android/iOS (no en Windows ni web).
  bool get _canScan =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _scanQr() async {
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const QrScanPage()),
    );
    if (code == null || !mounted) return;
    _code.text = code;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Código $code detectado. Escribe tu nombre y pulsa Unirse.')),
      );
    } else {
      await _run(() => widget.controller.joinRoom(name, code));
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final online = c.link == LinkStatus.connected;
    final name = _name.text.trim();
    return Scaffold(
      appBar: AppBar(title: const Text("Goblin's Gambit")),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: ListView(children: [
          if (c.notice != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(c.notice!, style: const TextStyle(color: Colors.amber)),
            ),
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nombre de usuario'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: online && !_busy && name.isNotEmpty
                ? () => _run(() => c.createRoom(name))
                : null,
            child: const Text('Nueva partida'),
          ),
          const Divider(height: 40),
          TextField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Código (ej. TURN-POET)'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: online && !_busy && name.isNotEmpty && _code.text.trim().isNotEmpty
                ? () => _run(() => c.joinRoom(name, _code.text))
                : null,
            child: const Text('Unirse'),
          ),
          if (_canScan) ...[
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: online && !_busy ? _scanQr : null,
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Escanear QR de la TV'),
            ),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 24),
          Text(online ? 'Conectado' : 'Conectando…',
              textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
    );
  }
}
