import 'arranque.dart';
import 'modulos/cuentas/modulo_cuentas.dart';
import 'modulos/localizacion/modulo_localizacion.dart';
import 'modulos/lavanderia/modulo_lavanderia.dart';
import 'modulos/personal/modulo_personal.dart';
import 'modulos/finanzas/modulo_finanzas.dart';
import 'modulos/pedidos_cliente/modulo_pedidos_cliente.dart';
import 'modulos/reparto/modulo_reparto.dart';
import 'modulos/afiliacion/modulo_afiliacion.dart';
import 'modulos/plataforma/modulo_plataforma.dart';
import 'modulos/procesamiento/modulo_procesamiento.dart';

/// App completa: los diez módulos juntos.
/// Para correr un solo módulo: flutter run -t lib/main_<modulo>.dart
Future<void> main() => arrancarApp([
  moduloCuentas,
  moduloLocalizacion,
  moduloLavanderia,
  moduloPersonal,
  moduloFinanzas,
  moduloPedidosCliente,
  moduloReparto,
  moduloAfiliacion,
  moduloPlataforma,
  moduloProcesamiento,
]);
