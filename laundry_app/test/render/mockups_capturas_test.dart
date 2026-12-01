// Captura cada pantalla que tiene mockup en Figma (WF-01…WF-18) para
// compararla con su imagen en ~/Documents/Lavanderia/Figma_mockups/imagenes.
// SHOTS_DIR=/ruta flutter test test/render/mockups_capturas_test.dart
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/core/contrato/modelos/lavanderia.dart';
import 'package:laundry_app/core/contrato/modelos/pedido.dart';
import 'package:laundry_app/modulos/afiliacion/pantallas/abrir_lavanderia_screen.dart';
import 'package:laundry_app/modulos/cuentas/pantallas/completar_perfil_screen.dart';
import 'package:laundry_app/modulos/cuentas/pantallas/login_screen.dart';
import 'package:laundry_app/modulos/finanzas/pantallas/finanzas_screen.dart';
import 'package:laundry_app/modulos/lavanderia/pantallas/admin_ciudad_screen.dart';
import 'package:laundry_app/modulos/lavanderia/pantallas/admin_home_screen.dart';
import 'package:laundry_app/modulos/lavanderia/pantallas/editar_lavanderia_screen.dart';
import 'package:laundry_app/modulos/localizacion/pantallas/client_home_screen.dart';
import 'package:laundry_app/modulos/pedidos_cliente/pantallas/nuevo_pedido_screen.dart';
import 'package:laundry_app/modulos/pedidos_cliente/pantallas/seguimiento_pedido_screen.dart';
import 'package:laundry_app/modulos/personal/pantallas/admin_empleados_screen.dart';
import 'package:laundry_app/modulos/personal/pantallas/convocatorias_empleado_screen.dart';
import 'package:laundry_app/modulos/plataforma/pantallas/superadmin_home_screen.dart';
import 'package:laundry_app/modulos/plataforma/pantallas/ticket_asistencia_screen.dart';
import 'package:laundry_app/modulos/procesamiento/pantallas/employee_home_screen.dart';
import 'package:laundry_app/modulos/procesamiento/pantallas/registrar_prendas_screen.dart';
import 'package:laundry_app/modulos/reparto/pantallas/repartidor_home_screen.dart';
import 'package:laundry_app/modulos/reparto/pantallas/ruta_encargo_screen.dart';

import 'mockups_harness.dart';

final _lav = Lavanderia.fromMap('lav1', {
  'nombre': 'Real Star', 'direccion': 'Sopocachi, La Paz', 'lat': -16.512,
  'lng': -68.128, 'activo': true, 'precioKg': 12,
  'precios': {'Terno': 35, 'Vestido': 50}, 'entregaDomicilio': true,
  'costoEnvio': 8, 'costoKmExtra': 2,
});

final _ped = Pedido.fromMap('P0142', {
  'clienteId': 'cli', 'clienteNombre': 'Ana Quispe', 'lavanderiaId': 'lav1',
  'lavanderiaNombre': 'Real Star',
  'prendas': {'Camisas / blusas': 3, 'Pantalones': 2, 'Chompas': 1},
  'estado': 'recibido', 'tipoEntrega': 'recojoDomicilio', 'costoPrendas': 118.6,
  'costoEnvio': 12, 'creadoEn': hace(const Duration(hours: 1)),
  'direccionRecojo': 'Av. 20 de Octubre #123', 'recojoLat': -16.509,
  'recojoLng': -68.126, 'repartidorUid': 'rep',
});

/// Solo corre cuando se piden capturas (SHOTS_DIR); son una herramienta de
/// comparación con Figma, no una prueba de la lógica.
final _sinCarpeta = Platform.environment['SHOTS_DIR'] == null;

void main() {
  setUpAll(cargarFuentes);
  final casos = <(String, String, Size, dynamic)>[
    ('wf01_login', '', tamMovil, () => const LoginScreen()),
    ('wf02b_completar', 'cli', tamMovil, () => const CompletarPerfilScreen()),
    ('wf03_inicio_cliente', 'cli', tamMovil, () => const ClientHomeScreen()),
    ('wf04_pedido', 'cli', tamMovil, () => NuevoPedidoScreen(lavanderia: _lav)),
    ('wf06_seguimiento', 'cli', tamMovil, () => const SeguimientoPedidoScreen(pedidoId: 'P0142')),
    ('wf06b_ticket', 'cli', tamMovil, () => const TicketAsistenciaScreen()),
    ('wf07_empleado', 'emp', tamMovil, () => const EmployeeHomeScreen()),
    ('wf08_recepcion', 'emp', tamMovil, () => RegistrarPrendasScreen(pedido: _ped, lavanderia: _lav)),
    ('wf05_ia', 'cli', tamMovil, () => const RegistrarPrendasScreen()),
    ('wf09_repartidor', 'rep', tamMovil, () => const RepartidorHomeScreen()),
    ('wf10_ruta', 'rep', tamMovil, () => RutaEncargoScreen(pedido: _ped, enCurso: true)),
    ('wf11_panel', 'adm', tamWeb, () => const AdminHomeScreen()),
    // Panel web con la ciudad 3D (en la prueba la ciudad es un fondo liso).
    ('wf11b_ciudad', 'adm', tamWeb, () => AdminCiudadScreen(lavanderia: _lav, onSinWebGL: () {})),
    ('wf12_servicios', 'adm', tamWeb, () => const EditarLavanderiaScreen()),
    ('wf13_empleados', 'adm', tamWeb, () => const AdminEmpleadosScreen()),
    ('wf14_finanzas', 'adm', tamWeb, () => const FinanzasScreen()),
    ('wf16_abrir', 'cli', tamMovil, () => const AbrirLavanderiaScreen()),
    ('wf17_convocatorias', 'emp', tamMovil, () => const ConvocatoriasEmpleadoScreen()),
    ('wf18_superadmin', 'sa', tamWeb, () => const SuperadminHomeScreen()),
  ];
  testWidgets('wf02_registro', skip: _sinCarpeta, (tester) async {
    await capturar(tester, 'wf02_registro', const LoginScreen(), uid: 'nadie',
        accion: (t) async => t.tap(find.text('Regístrate')));
  });
  final solo = const String.fromEnvironment('SOLO');
  for (final c in casos) {
    if (solo.isNotEmpty && !c.$1.contains(solo)) continue;
    testWidgets(c.$1, skip: _sinCarpeta, (tester) async {
      await capturar(tester, c.$1, (c.$4 as dynamic)(), uid: c.$2.isEmpty ? 'nadie' : c.$2, tam: c.$3);
    });
  }
}
