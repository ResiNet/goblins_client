import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../assets/game_assets.dart';
import '../update/update_prompt.dart';
import '../update/update_service.dart';
import 'widgets/game_widgets.dart';

/// Pantalla de carga: muestra [text] durante [duration]; mientras tanto comprueba si hay una
/// versión nueva ([updateCheck]). Al terminar ambas cosas: si hay actualización, muestra la
/// pantalla de actualización (saltable salvo que sea obligatoria); si no, pasa a [child].
/// La conexión de la app ya se está estableciendo en segundo plano.
/// Imagen opcional: assets/ui/splash.(png|webp|jpg); si no existe, usa un goblin tachado.
class SplashPage extends StatefulWidget {
  const SplashPage({
    super.key,
    required this.child,
    this.updateCheck,
    this.text = 'Hdeste70 no es goblin',
    this.duration = const Duration(seconds: 5),
  });

  final Widget child;
  final Future<UpdateInfo?>? updateCheck;
  final String text;
  final Duration duration;

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  Timer? _timer;
  bool _timerDone = false;
  bool _checked = false;
  bool _skipped = false;
  UpdateInfo? _update;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, () {
      if (mounted) setState(() => _timerDone = true);
    });
    final check = widget.updateCheck;
    if (check == null) {
      _checked = true;
    } else {
      // Máximo 8 s esperando: sin internet no se bloquea la app.
      check.timeout(const Duration(seconds: 8), onTimeout: () => null).then((u) {
        if (mounted) {
          setState(() {
            _update = u;
            _checked = true;
          });
        }
      }).catchError((_) {
        if (mounted) setState(() => _checked = true);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _timerDone && _checked;
    final Widget content;
    if (!ready) {
      content = _splash(context);
    } else if (_update != null && !_skipped) {
      content = UpdatePrompt(
        key: const ValueKey('update'),
        info: _update!,
        onLater: _update!.force ? null : () => setState(() => _skipped = true),
      );
    } else {
      content = KeyedSubtree(key: const ValueKey('app'), child: widget.child);
    }
    return AnimatedSwitcher(duration: const Duration(milliseconds: 500), child: content);
  }

  Widget _splash(BuildContext context) {
    return Scaffold(
      key: const ValueKey('splash'),
      backgroundColor: const Color(0xFF10150F),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SafeAsset(
              GameAssets.splash,
              width: 220,
              fit: BoxFit.contain,
              fallback: (_) => const Stack(alignment: Alignment.center, children: [
                RoleBadge('goblin', size: 96),
                Icon(Icons.block, size: 132, color: Colors.redAccent),
              ]),
            ),
            const SizedBox(height: 28),
            Text(
              widget.text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 36),
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(height: 14),
            Text(
              widget.updateCheck != null && !_checked ? 'Buscando actualizaciones…' : ' ',
              style: const TextStyle(color: Colors.white70),
            ),
          ]),
        ),
      ),
    );
  }
}
