import 'arranque.dart';
import 'modulos/plataforma/modulo_plataforma.dart';

/// Solo este módulo (más el inicio de sesión de S1).
/// Correr: flutter run -d chrome -t lib/main_plataforma.dart
Future<void> main() =>
    arrancarApp([moduloPlataforma], presentado: moduloPlataforma);
