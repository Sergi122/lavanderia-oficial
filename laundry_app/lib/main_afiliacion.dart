import 'arranque.dart';
import 'modulos/afiliacion/modulo_afiliacion.dart';

/// Solo este módulo (más el inicio de sesión de S1).
/// Correr: flutter run -d chrome -t lib/main_afiliacion.dart
Future<void> main() =>
    arrancarApp([moduloAfiliacion], presentado: moduloAfiliacion);
