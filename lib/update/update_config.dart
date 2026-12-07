/// Configuración de las actualizaciones.
///
/// [versionUrl] es la URL PÚBLICA de `version.json` (archivo en la raíz del repositorio).
/// Si tu rama principal se llama `master` en vez de `main`, cámbialo en la URL.
/// Si pones TU_USUARIO en la URL, las actualizaciones quedan desactivadas.
abstract final class UpdateConfig {
  static const versionUrl =
      'https://raw.githubusercontent.com/ResiNet/goblins_client/refs/heads/main/version.json';

  static bool get enabled => !versionUrl.contains('TU_USUARIO');
}
