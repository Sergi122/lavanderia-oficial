import 'arranque.dart';
import 'modulos/reparto/modulo_reparto.dart';

/// Solo este módulo (más el inicio de sesión de S1).
/// Correr: flutter run -d chrome -t lib/main_reparto.dart
Future<void> main() => arrancarApp([moduloReparto], presentado: moduloReparto);
