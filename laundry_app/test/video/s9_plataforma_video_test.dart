// Capturas del video de defensa del Sprint 9 · Administración de la plataforma.
// VIDEO_DIR=/ruta flutter test test/video/s9_plataforma_video_test.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/modulos/plataforma/pantallas/superadmin_home_screen.dart';
import 'package:laundry_app/modulos/plataforma/pantallas/ticket_asistencia_screen.dart';

import 'captura_video.dart';

Future<dynamic> sembrarS9() async {
  final db = await sembrar();
  Timestamp hace(int h) => Timestamp.fromDate(DateTime.now().subtract(Duration(hours: h)));
  final u = db.collection('usuarios');
  for (final id in ['cli', 'emp', 'rep', 'adm', 'sa']) {
    await u.doc(id).update({'activo': true, 'creadoEn': hace(24 * 20)});
  }
  await u.doc('rep').update({'telefono': '75055555'});
  await u.doc('sus').set({'nombre': 'Pedro Suárez', 'email': 'pedro@correo.com', 'role': 'cliente', 'activo': false,
    'motivoSuspension': 'Pedidos falsos repetidos', 'creadoEn': hace(30)});
  await u.doc('rep2').set({'nombre': 'Rodrigo Huanca', 'email': 'rodrigo@correo.com', 'role': 'repartidor', 'activo': true,
    'telefono': '76066666', 'disponibleEncargos': false, 'creadoEn': hace(5)});
  await db.collection('lavanderias').doc('lav2').set({
    'nombre': 'Eco-Lujo', 'direccion': 'Miraflores, La Paz', 'lat': -16.5035, 'lng': -68.1195, 'activo': true,
    'servicios': ['Lavado'], 'creadoEn': hace(48)});
  await db.collection('lavanderias').doc('lav3').set({
    'nombre': 'Lavandería Cerrada', 'direccion': 'Centro', 'lat': -16.4960, 'lng': -68.1330, 'activo': false,
    'servicios': ['Lavado']});
  final t = db.collection('tickets_soporte');
  await t.doc('t1').set({'asunto': 'Prenda dañada o perdida', 'categoria': 'Prenda dañada o perdida',
    'mensaje': 'Me devolvieron una camisa con una mancha que no tenía.', 'pedidoId': 'P0142', 'autorUid': 'cli',
    'autorNombre': 'Ana Quispe', 'rolAutor': 'cliente', 'lavanderiaId': 'lav1', 'lavanderiaNombre': 'Real Star',
    'estado': 'abierto', 'respuesta': '', 'creadoEn': hace(3)});
  await t.doc('t2').set({'asunto': 'Demora', 'categoria': 'Demora', 'mensaje': 'Mi pedido tardó dos días más de lo prometido.',
    'pedidoId': 'P0120', 'autorUid': 'cli', 'autorNombre': 'Ana Quispe', 'rolAutor': 'cliente', 'estado': 'resuelto',
    'respuesta': 'Hablamos con la lavandería: te devuelven el costo del envío.', 'creadoEn': hace(50)});
  return db;
}

const _web = Size(1280, 820);
Future<void> _seccion(WidgetTester t, String s) async {
  await t.tap(find.text(s).first);
  await pumpVarias(t, 6);
}

void main() {
  setUpAll(cargarFuentesVideo);
  final skip = sinCarpetaVideo;
  const lateral = ['Cuentas', 'Lavanderías por aprobar', 'Repartidores por aprobar', 'Lavanderías', 'Repartidores',
    'Pedidos', 'Tickets', 'Estadísticas'];

  testWidgets('s9_cuentas', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS9);
    await capturarVideo(t, 's9_cuentas', const SuperadminHomeScreen(), uid: 'sa', db: db, tam: _web,
        textos: [...lateral, 'Buscar por nombre o correo', 'NOMBRE', 'ROL', 'ESTADO', 'Pedro Suárez', 'Ana Quispe']);
  });
  testWidgets('s9_usuario', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS9);
    await capturarVideo(t, 's9_usuario', const SuperadminHomeScreen(), uid: 'sa', db: db, tam: _web,
        textos: ['Rol', 'Guardar rol', 'Suspender cuenta', 'Reactivar cuenta', 'Ana Quispe'], accion: (t) async {
      await t.tap(find.text('Ana Quispe').first);
      await pumpVarias(t, 6);
    });
  });
  testWidgets('s9_suspender', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS9);
    await capturarVideo(t, 's9_suspender', const SuperadminHomeScreen(), uid: 'sa', db: db, tam: _web,
        textos: ['¿Suspender a', 'Motivo', 'Suspender cuenta', 'Cancelar'], accion: (t) async {
      await t.tap(find.text('Ana Quispe').first);
      await pumpVarias(t, 6);
      await t.tap(find.text('Suspender cuenta').last);
      await pumpVarias(t, 6);
    });
  });
  testWidgets('s9_reactivar', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS9);
    await capturarVideo(t, 's9_reactivar', const SuperadminHomeScreen(), uid: 'sa', db: db, tam: _web,
        textos: ['Reactivar cuenta', 'Pedro Suárez', 'Pedidos falsos'], accion: (t) async {
      await t.tap(find.text('Pedro Suárez').first);
      await pumpVarias(t, 6);
    });
  });
  testWidgets('s9_mapa', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS9);
    await capturarVideo(t, 's9_mapa', const SuperadminHomeScreen(), uid: 'sa', db: db, tam: _web,
        textos: ['Buscar lavandería o zona', 'activas', 'desactivadas', 'Real Star', 'Eco-Lujo', 'Lavandería Cerrada',
          'Publicada en el mapa'], accion: (t) async {
      // .last: el primer «Lavanderías» es el del logo «Unión de Lavanderías»
      await t.tap(find.text('Lavanderías').last);
      await pumpVarias(t, 6);
      final f = find.text('Real Star');
      if (f.evaluate().isNotEmpty) { await t.tap(f.last); await pumpVarias(t, 30); }
    });
  });
  testWidgets('s9_repartidores', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS9);
    await capturarVideo(t, 's9_repartidores', const SuperadminHomeScreen(), uid: 'sa', db: db, tam: _web,
        textos: ['Diego Mamani', 'Rodrigo Huanca', 'Repartidores activos'], accion: (t) async {
      await _seccion(t, 'Repartidores');
    });
  });
  testWidgets('s9_pedidos', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS9);
    await capturarVideo(t, 's9_pedidos', const SuperadminHomeScreen(), uid: 'sa', db: db, tam: _web,
        textos: ['Todos los pedidos de la red', 'P0142', 'Real Star', 'Últimos'], accion: (t) async {
      await _seccion(t, 'Pedidos');
    });
  });
  testWidgets('s9_tickets', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS9);
    await capturarVideo(t, 's9_tickets', const SuperadminHomeScreen(), uid: 'sa', db: db, tam: _web,
        textos: ['Prenda dañada o perdida', 'Ana Quispe', 'P0142', 'Responder y resolver', 'mancha'], accion: (t) async {
      await _seccion(t, 'Tickets');
    });
  });
  testWidgets('s9_responder', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS9);
    await capturarVideo(t, 's9_responder', const SuperadminHomeScreen(), uid: 'sa', db: db, tam: _web,
        textos: ['Responder:', 'Respuesta (la verá quien lo abrió)', 'Enviar respuesta', 'Cancelar'], accion: (t) async {
      await _seccion(t, 'Tickets');
      await t.tap(find.text('Responder y resolver').first);
      await pumpVarias(t, 6);
    });
  });
  testWidgets('s9_metricas', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS9);
    await capturarVideo(t, 's9_metricas', const SuperadminHomeScreen(), uid: 'sa', db: db, tam: _web,
        textos: ['Hoy', '7 días', 'Este mes', 'Este año', 'Todo', 'Usuarios', 'Lavanderías', 'Pedidos', 'Repartidores'],
        accion: (t) async {
      await _seccion(t, 'Estadísticas');
      await t.tap(find.text('Este mes').last);
      await pumpVarias(t, 6);
    });
  });
  testWidgets('s9_ticket_cliente', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS9);
    await capturarVideo(t, 's9_ticket_cliente', const TicketAsistenciaScreen(), uid: 'cli', db: db,
        tam: const Size(390, 1300),
        textos: ['Pedido relacionado', 'Motivo', 'Prenda dañada o perdida', 'Cuéntanos qué pasó', 'Adjuntar foto',
          'Enviar ticket', 'Mis tickets', 'Hablamos con la lavandería', 'Demora', 'Resuelto', 'En revisión']);
  });
  testWidgets('s9_ticket_error', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS9);
    await capturarVideo(t, 's9_ticket_error', const TicketAsistenciaScreen(), uid: 'cli', db: db,
        tam: const Size(390, 1300), textos: ['Elige qué pasó', 'Enviar ticket'], accion: (t) async {
      final b = find.text('Enviar ticket');
      await t.ensureVisible(b); await pumpVarias(t, 2);
      await t.tap(b); await t.pump(const Duration(milliseconds: 300));
    });
  });
}
