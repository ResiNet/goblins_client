import 'package:material_ui/material_ui.dart';

import 'update_service.dart';

/// Pantalla "Hay una versión nueva". Si [onLater] es null, la actualización es obligatoria.
class UpdatePrompt extends StatelessWidget {
  const UpdatePrompt({super.key, required this.info, this.onLater});
  final UpdateInfo info;
  final VoidCallback? onLater;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF10150F),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.system_update, size: 72, color: Colors.amber),
              const SizedBox(height: 16),
              Text('Hay una versión nueva',
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('Versión ${info.version}${info.force ? ' · actualización obligatoria' : ''}'),
              if (info.notes.isNotEmpty) ...[
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(info.notes),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton.icon(
                icon: const Icon(Icons.download),
                label: const Text('Descargar actualización'),
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final ok = await UpdateService.openDownload(info.apkUrl);
                  messenger.showSnackBar(SnackBar(
                    content: Text(ok
                        ? 'Cuando termine la descarga, ábrela para instalar.'
                        : 'No se pudo abrir el enlace de descarga.'),
                  ));
                },
              ),
              if (onLater != null) ...[
                const SizedBox(height: 8),
                TextButton(onPressed: onLater, child: const Text('Más tarde')),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
