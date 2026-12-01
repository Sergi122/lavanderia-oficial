import 'dart:io';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/core/sesion/auth_repository.dart';
import 'package:laundry_app/core/contrato/datos/pedido_repository.dart';
import 'package:laundry_app/modulos/pedidos_cliente/pantallas/comprobante_screen.dart';
import 'package:laundry_app/modulos/pedidos_cliente/pantallas/historial_pedidos_screen.dart';
import 'package:laundry_app/modulos/personal/pantallas/mi_actividad_screen.dart';
import 'package:laundry_app/core/contrato/modelos/app_user.dart';
import 'package:laundry_app/core/contrato/modelos/pedido.dart';

Pedido _p(String id, String estado, int diasAtras) => Pedido.fromMap(id, {
      'clienteId': 'c',
      'clienteNombre': 'Ana Quispe',
      'lavanderiaId': 'l1',
      'lavanderiaNombre': 'Real Star',
      'prendas': {'Camisas / blusas': 3, 'Jeans': 2},
      'estado': estado,
      'tipoEntrega': 'clienteLleva',
      'costoPrendas': 48,
      'costoEnvio': 0,
      'creadoEn': Timestamp.fromDate(DateTime.now().subtract(Duration(days: diasAtras))),
    });

Future<void> _foto(WidgetTester tester, GlobalKey key, String nombre) async {
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1.2);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(Platform.environment['SHOTS_DIR'] ?? '/tmp');
    File('${dir.path}/$nombre.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<void> _pintar(WidgetTester tester, Widget w, List<Override> o, String nombre) async {
  final key = GlobalKey();
  await tester.binding.setSurfaceSize(const Size(400, 860));
  await tester.pumpWidget(ProviderScope(
    overrides: o,
    child: MaterialApp(home: RepaintBoundary(key: key, child: w)),
  ));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  expect(tester.takeException(), isNull);
  await _foto(tester, key, nombre);
}

void main() {
  final pedidos = [_p('abcde1', 'entregado', 12), _p('fghij2', 'enProceso', 1), _p('klmno3', 'entregado', 400)];

  testWidgets('WF-09 historial de pedidos', (tester) async {
    await _pintar(tester, const HistorialPedidosScreen(),
        [misPedidosProvider.overrideWith((ref) => Stream.value(pedidos))], 'wf09_historial');
    expect(find.textContaining('P-ABCDE'), findsOneWidget);
    expect(find.textContaining('P-KLMNO'), findsNothing); // fuera de los últimos 3 meses
  });

  testWidgets('WF-18 comprobante digital', (tester) async {
    await _pintar(tester, ComprobanteScreen(pedido: pedidos.first), const [], 'wf18_comprobante');
    expect(find.textContaining('Total: Bs 48.00'), findsOneWidget);
    expect(find.text('Descargar PDF'), findsOneWidget);
  });

  testWidgets('WF-15 mi actividad', (tester) async {
    final u = AppUser.fromMap('e1', {'nombre': 'Carlos', 'role': 'empleado', 'actividad': 'lavando'});
    await _pintar(tester, const MiActividadScreen(),
        [currentAppUserProvider.overrideWith((ref) => Stream.value(u))], 'wf15_actividad');
    expect(find.text('Lavadora'), findsOneWidget);
  });
}
