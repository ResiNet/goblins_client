import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'update_config.dart';

/// Datos de una versión más nueva que la instalada.
class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.build,
    required this.apkUrl,
    this.notes = '',
    this.force = false,
  });

  final String version, apkUrl, notes;
  final int build;
  final bool force; // true = no se puede saltar

  /// Interpreta el JSON publicado. Devuelve null si no hay nada que actualizar.
  /// Se compara el NÚMERO DE BUILD (lo que va tras el "+" en `version:` del pubspec).
  static UpdateInfo? parse(Map<String, dynamic> json, int localBuild) {
    final build = (json['build'] as num?)?.toInt() ?? 0;
    final apk = json['apkUrl']?.toString();
    if (apk == null || apk.isEmpty || build <= localBuild) return null;
    final minBuild = (json['minBuild'] as num?)?.toInt() ?? 0;
    return UpdateInfo(
      version: json['version']?.toString() ?? '$build',
      build: build,
      apkUrl: apk,
      notes: json['notes']?.toString() ?? '',
      force: json['force'] == true || localBuild < minBuild,
    );
  }
}

class UpdateService {
  /// Consulta la versión publicada. Nunca lanza: sin internet o con error, devuelve null.
  /// Solo actúa en Android (iOS sin firmar y Windows no se actualizan desde la app).
  static Future<UpdateInfo?> check() async {
    if (!UpdateConfig.enabled) return null;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final info = await PackageInfo.fromPlatform();
      final local = int.tryParse(info.buildNumber) ?? 0;
      final json = await _getJson(UpdateConfig.versionUrl);
      return UpdateInfo.parse(json, local);
    } catch (e) {
      debugPrint('UpdateService: no se pudo comprobar ($e)');
      return null;
    }
  }

  static Future<Map<String, dynamic>> _getJson(String url) async {
    // El parámetro t evita que una caché intermedia devuelva un JSON viejo.
    final uri = Uri.parse(url).replace(queryParameters: {
      ...Uri.parse(url).queryParameters,
      't': DateTime.now().millisecondsSinceEpoch.toString(),
    });
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 6));
      final resp = await req.close().timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) throw HttpException('HTTP ${resp.statusCode}');
      final body = await resp.transform(utf8.decoder).join().timeout(const Duration(seconds: 6));
      return Map<String, dynamic>.from(jsonDecode(body) as Map);
    } finally {
      client.close(force: true);
    }
  }

  /// Abre la descarga del APK en el navegador; al terminar, el usuario lo abre para instalar.
  static Future<bool> openDownload(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
}
