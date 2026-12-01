// Capturas del video de defensa del Sprint 5 · Control de finanzas.
// VIDEO_DIR=/ruta flutter test test/video/s5_finanzas_video_test.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/modulos/finanzas/pantallas/finanzas_screen.dart';
import 'dart:io';

import 'package:laundry_app/modulos/finanzas/widgets/finanzas_widgets.dart';
import 'package:laundry_app/modulos/finanzas/widgets/informe_tab.dart';

import 'captura_video.dart';

Future<dynamic> sembrarS5() async {
  final db = await sembrar();
  final hoy = DateTime.now();
  Timestamp dia(int d, [int h = 12]) => Timestamp.fromDate(DateTime(hoy.year, hoy.month, d, h));
  final u = db.collection('usuarios');
  await u.doc('emp').update({'salarioEmpleado': 2500});
  await u.doc('emp2').set({
    'nombre': 'Carla Rojas', 'email': 'carla@correo.com', 'role': 'empleado', 'lavanderiaId': 'lav1',
    'salarioEmpleado': 2300,
  });
  final p = db.collection('pedidos');
  final montos = [295.0, 340.5, 260.0, 410.0, 285.0, 320.0, 480.0, 275.5, 332.0, 299.0, 460.0, 388.0, 530.0, 315.0, 290.0, 365.0, 410.0, 255.0];
  for (var i = 0; i < montos.length; i++) {
    final d = 1 + (i * 25 ~/ montos.length);
    if (d > hoy.day) break;
    await p.doc('F${100 + i}').set({
      'clienteId': 'c$i', 'clienteNombre': 'Cliente $i', 'lavanderiaId': 'lav1', 'lavanderiaNombre': 'Real Star',
      'prendas': {'Camisas / blusas': 3}, 'estado': 'entregado', 'tipoEntrega': 'clienteLleva',
      'costoPrendas': montos[i], 'costoEnvio': 0, 'creadoEn': dia(d),
    });
  }
  final e = db.collection('lavanderias').doc('lav1').collection('egresos');
  final gastos = [
    ('Electricidad — factura de noviembre', 320.0, 5), ('Agua — factura de noviembre', 140.0, 6),
    ('Detergente — 2 bidones', 180.0, 9), ('Suavizante', 95.0, 12),
    ('Mantenimiento de lavadora — cambio de correa', 250.0, 18), ('Bolsas para entrega', 40.0, 21),
  ];
  for (final (i, g) in gastos.indexed) {
    if (g.$3 > hoy.day) continue;
    await e.doc('g$i').set({'descripcion': g.$1, 'monto': g.$2, 'fecha': dia(g.$3), 'creadoPor': 'adm'});
  }
  return db;
}

const _web = Size(1280, 820);

Future<void> _tab(WidgetTester t, String s) async {
  await t.tap(find.text(s).first);
  await pumpVarias(t, 4);
}

void main() {
  setUpAll(cargarFuentesVideo);
  final skip = sinCarpetaVideo;

  testWidgets('s5_resumen', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS5);
    await capturarVideo(t, 's5_resumen', const FinanzasScreen(), uid: 'adm', db: db, tam: const Size(1280, 1900),
        textos: ['Resumen', 'Gastos', 'Planilla', 'Informe', '7 días', 'Mes', 'Año', 'Agregar gasto',
          'De dónde entra y en qué se va', 'Ingresos vs. egresos', 'Toca una barra', 'Cuatro números',
          'Pedidos cobrados', 'Ticket promedio', 'Por cobrar', 'Planilla del', 'Balance', 'Queda',
          'tipo:GraficoIngresosEgresos', 'tipo:TablaResumenPeriodo', 'tipo:RejillaSalud']);
  });
  testWidgets('s5_semana', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS5);
    await capturarVideo(t, 's5_semana', const FinanzasScreen(), uid: 'adm', db: db, tam: const Size(1280, 1900),
        textos: ['7 días', 'Mes', 'Año', 'tipo:GraficoIngresosEgresos', 'tipo:TablaResumenPeriodo'], accion: (t) async {
      await t.tap(find.text('7 días').first);
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s5_detalle_dia', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS5);
    await capturarVideo(t, 's5_detalle_dia', const FinanzasScreen(), uid: 'adm', db: db, tam: const Size(1280, 1900),
        textos: ['Entró', 'Salió', 'Ingresos', 'Egresos'], accion: (t) async {
      final g = find.byType(GraficoIngresosEgresos);
      final r = t.getRect(g);
      await t.tapAt(Offset(r.left + 44 + (r.width - 44) * 0.62, r.bottom - 60));
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s5_gastos', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS5);
    await capturarVideo(t, 's5_gastos', const FinanzasScreen(), uid: 'adm', db: db, tam: const Size(1280, 1400),
        textos: ['En qué se va el dinero', 'Electricidad', 'Detergente', 'Mantenimiento', 'Movimientos',
          'toca uno', 'Agregar gasto'], accion: (t) async { await _tab(t, 'Gastos'); });
  });
  testWidgets('s5_planilla', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS5);
    await capturarVideo(t, 's5_planilla', const FinanzasScreen(), uid: 'adm', db: db, tam: const Size(1280, 1100),
        textos: ['Planilla del período', 'Juan Choque', 'Carla Rojas', 'Gestionar equipo', 'Bs 2500', 'Bs 2300'],
        accion: (t) async { await _tab(t, 'Planilla'); });
  });
  testWidgets('s5_egreso', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS5);
    await capturarVideo(t, 's5_egreso', const FinanzasScreen(), uid: 'adm', db: db, tam: _web,
        textos: ['Registrar egreso', 'Electricidad', 'Agua', 'Detergente', 'Suavizante', 'Mantenimiento de lavadora',
          'Otro', 'Ej. factura de octubre', 'Monto (Bs)', 'Fecha:', 'Adjuntar factura (opcional)', 'Guardar egreso', 'Cancelar'],
        accion: (t) async {
      await t.tap(find.text('Agregar gasto').first);
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s5_egreso_error', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS5);
    await capturarVideo(t, 's5_egreso_error', const FinanzasScreen(), uid: 'adm', db: db, tam: _web,
        textos: ['Registrar egreso', 'El monto debe ser mayor', 'Monto (Bs)', 'Guardar egreso'], accion: (t) async {
      await t.tap(find.text('Agregar gasto').first);
      await pumpVarias(t, 4);
      final campos = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
      await t.enterText(campos.last, '0');
      await t.tap(find.text('Guardar egreso'));
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s5_informe', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS5);
    await capturarVideo(t, 's5_informe', const FinanzasScreen(), uid: 'adm', db: db, tam: const Size(1280, 1100),
        textos: ['Informe en PDF', 'Resumen de ingresos y egresos', 'Siempre va incluido', 'Gastos por categoría',
          'Detalle de gastos día por día', 'Planilla de empleados', 'Descargar PDF', 'Compartir / enviar'],
        accion: (t) async { await _tab(t, 'Informe'); });
  });
  testWidgets('s5_pdf', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS5);
    await capturarVideo(t, 's5_pdf_tab', const FinanzasScreen(), uid: 'adm', db: db, tam: const Size(1280, 1100),
        textos: ['Descargar PDF'], accion: (t) async {
      await _tab(t, 'Informe');
      final w = t.widget<InformeTab>(find.byType(InformeTab));
      final bytes = await t.runAsync(() => generarInformePdf(
            datos: w.datos, lavanderia: w.lavanderia, categorias: true, detalle: true, planilla: true));
      File('${Platform.environment['VIDEO_DIR']}/s5_informe.pdf').writeAsBytesSync(bytes!);
    });
  });
}
