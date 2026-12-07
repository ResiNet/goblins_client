import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/card_catalog.dart';

/// Rutas de las imágenes del juego. Todas son OPCIONALES: si un archivo no
/// existe, la app dibuja un sustituto (icono/color) y sigue funcionando.
///
/// Nombres esperados (sin extensión; vale .png, .webp, .jpg o .jpeg):
///   assets/cards/<cardId>.png      accuse, remove, cloak, dagger, dragon, council,
///                                  draw, gold-chest, gold-coins, robin-hood, testify,
///                                  reveal, extra-life, king, wizard   (+ back.png = dorso)
///   assets/avatars/<n>.png         1.png ... 16.png  (n = avatarId)
///   assets/roles/hero.png, goblin.png
///   assets/coins/gold.png          moneda de oro
///   assets/ui/commonwealth.png     bote común      assets/ui/dragon.png
///   assets/ui/shield.png  cloak.png  accusation.png  skull.png  splash.png (pantalla de carga)
///   assets/backgrounds/day.png  night.png  table.png
abstract final class GameAssets {
  /// Cuántos avatares ofrece el selector del lobby: el mayor número N con un archivo
  /// assets/avatars/N.(png|webp|jpg). Si no hay ninguno, 16 (con iconos sustitutos).
  static int get avatarCount => _avatarCount;
  static int _avatarCount = 16;

  static String card(String id) => 'assets/cards/$id';
  static const cardBack = 'assets/cards/back';
  static String avatar(int n) => 'assets/avatars/$n';
  static String role(String r) => 'assets/roles/$r';
  static const goldCoin = 'assets/coins/gold';
  static const commonwealth = 'assets/ui/commonwealth';
  static const dragon = 'assets/ui/dragon';
  static const shield = 'assets/ui/shield';
  static const cloak = 'assets/ui/cloak';
  static const accusation = 'assets/ui/accusation';
  static const skull = 'assets/ui/skull';
  static const splash = 'assets/ui/splash'; // imagen opcional de la pantalla de carga
  static const bgDay = 'assets/backgrounds/day';
  static const bgNight = 'assets/backgrounds/night';
  static const bgTable = 'assets/backgrounds/table';

  static const _exts = ['png', 'webp', 'jpg', 'jpeg'];
  static Set<String> _present = {};

  /// ruta en minúsculas -> ruta real. Así "Accuse.PNG" o "assets/Cards/..." también valen
  /// (Windows no distingue mayúsculas, pero Android sí).
  static Map<String, String> _lower = {};

  /// Llamar una vez al arrancar: lee qué archivos hay realmente empaquetados.
  static Future<void> init() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      _present = manifest.listAssets().toSet();
      _lower = {for (final a in _present) a.toLowerCase(): a};
      var maxAvatar = 0;
      final re = RegExp(r'^assets/avatars/(\d+)\.(png|webp|jpg|jpeg)$');
      for (final a in _lower.keys) {
        final n = int.tryParse(re.firstMatch(a)?.group(1) ?? '');
        if (n != null && n > maxAvatar) maxAvatar = n;
      }
      if (maxAvatar > 0) _avatarCount = maxAvatar;
    } catch (_) {
      _present = {};
      _lower = {};
    }
    if (kDebugMode) _report();
  }

  /// Devuelve la ruta real con extensión, o null si ese asset no existe todavía.
  static String? find(String base) {
    final b = base.toLowerCase();
    for (final e in _exts) {
      final real = _lower['$b.$e'];
      if (real != null) return real;
    }
    return null;
  }

  /// Solo en modo debug: dice en la consola qué se ha empaquetado y qué falta.
  static void _report() {
    final missing = <String>[];
    void need(String base) {
      if (find(base) == null) missing.add(base.replaceFirst('assets/', ''));
    }

    for (final d in CardCatalog.all) {
      need(card(d.id));
    }
    need(cardBack);
    need(role('hero'));
    need(role('goblin'));
    need(goldCoin);
    for (final b in [commonwealth, dragon, shield, cloak, accusation, skull, splash, bgDay, bgNight, bgTable]) {
      need(b);
    }
    debugPrint('GameAssets: ${_present.length} archivos empaquetados · avatares detectados: $_avatarCount');
    if (_present.isEmpty) {
      debugPrint('GameAssets: NO hay ningún asset empaquetado. Revisa el bloque "assets:" de '
          'pubspec.yaml y PARA y vuelve a ejecutar la app (el hot reload no vale).');
    }
    if (missing.isNotEmpty) {
      debugPrint('GameAssets: faltan (se usará icono sustituto): ${missing.join(', ')}');
    }
  }
}

/// Imagen con sustituto automático cuando el archivo no existe.
class SafeAsset extends StatelessWidget {
  const SafeAsset(
    this.base, {
    super.key,
    required this.fallback,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  final String base;
  final double? width, height;
  final BoxFit fit;
  final WidgetBuilder fallback;

  @override
  Widget build(BuildContext context) {
    final path = GameAssets.find(base);
    if (path == null) return fallback(context);
    return Image.asset(
      path,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (c, e, s) => fallback(c),
    );
  }
}
