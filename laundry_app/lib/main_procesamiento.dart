import 'arranque.dart';
import 'modulos/procesamiento/modulo_procesamiento.dart';

/// Solo este módulo (más el inicio de sesión de S1).
/// Correr: flutter run -d chrome -t lib/main_procesamiento.dart
Future<void> main() =>
    arrancarApp([moduloProcesamiento], presentado: moduloProcesamiento);
