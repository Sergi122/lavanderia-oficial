// Capturas del video de defensa del Sprint 3 · Configuración y monitoreo de la lavandería.
// VIDEO_DIR=/ruta flutter test test/video/s3_lavanderia_video_test.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/core/contrato/modelos/lavanderia.dart';
import 'package:laundry_app/modulos/lavanderia/pantallas/admin_ciudad_screen.dart';
import 'package:laundry_app/modulos/lavanderia/pantallas/admin_home_screen.dart';
import 'package:laundry_app/modulos/lavanderia/pantallas/editar_lavanderia_screen.dart';
import 'package:laundry_app/modulos/lavanderia/pantallas/historial_clientes_screen.dart';

import 'captura_video.dart';

const _textosPanel = [
  'Buscar pedido por código o cliente', 'Servicios y precios', 'Empleados', 'Finanzas', 'Clientes',
  'Detalle', 'Pedidos', 'Equipo', 'En obra', 'Reseñas', 'tooltip:Avisos', 'Mi local', 'Ver la ciudad',
  'tipo:Ciudad3DView',
];

Future<dynamic> sembrarS3() async {
  final db = await sembrar();
  final ahora = DateTime.now();
  Timestamp hace(int h) => Timestamp.fromDate(ahora.subtract(Duration(hours: h)));
  await db.collection('lavanderias').doc('lav1').update({
    'horarioAtencion': {'dias': [1, 2, 3, 4, 5, 6], 'horaApertura': '08:00', 'horaCierre': '19:00'},
    'maquinas': ['lavadora', 'secadora', 'plancha'],
  });
  await db.collection('usuarios').doc('emp2').set({
    'nombre': 'Carla Rojas', 'email': 'carla@correo.com', 'role': 'empleado', 'lavanderiaId': 'lav1',
    'actividad': 'recepcion',
  });
  final cal = db.collection('lavanderias').doc('lav1').collection('calificaciones');
  final res = [
    (5, 'Excelente, mi terno quedó impecable.', 2), (4, 'Muy bien, solo tardó un poco.', 20),
    (5, 'Rápidos y amables.', 40), (2, 'Me devolvieron una camisa arrugada.', 70),
  ];
  for (final (i, r) in res.indexed) {
    await cal.doc('P01$i').set({'autorUid': 'c$i', 'estrellas': r.$1, 'comentario': r.$2, 'fecha': hace(r.$3)});
  }
  await db.collection('solicitudes_empleado').doc('post1').set({
    'uid': 'post1', 'nombre': 'Marco Huanca', 'lavanderiaId': 'lav1', 'estado': 'pendiente',
    'telefono': '71111111', 'creadoEn': hace(3),
  });
  await db.collection('intenciones_pedido').doc('c9').set({
    'clienteNombre': 'Mario Paredes', 'lavanderiaId': 'lav1', 'lat': -16.505, 'lng': -68.122,
    'estado': 'armando', 'actualizadoEn': hace(0),
  });
  await db.collection('pedidos').doc('P0139').update({'estado': 'entregado', 'costoPrendas': 85.0});
  return db;
}

Lavanderia _lav(dynamic db) => Lavanderia.fromMap('lav1', {
      'nombre': 'Real Star', 'direccion': 'Sopocachi, La Paz', 'lat': -16.512, 'lng': -68.128,
      'activo': true, 'propietarioUid': 'adm', 'servicios': ['Lavado', 'Planchado'], 'precioKg': 12,
      'precios': {'Terno': 35, 'Vestido': 50, 'Edredón': 40}, 'entregaDomicilio': true,
      'costoEnvio': 8, 'costoKmExtra': 2, 'descuentoPorDocena': 10, 'descuentoMaximoPorcentaje': 25,
      'descripcion': 'Lavado ecológico y planchado a vapor en Sopocachi.',
    });

const _web = Size(1280, 820);

void main() {
  setUpAll(cargarFuentesVideo);
  final skip = sinCarpetaVideo;

  testWidgets('s3_panel_web', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS3);
    await capturarVideo(t, 's3_panel_web', AdminCiudadScreen(lavanderia: _lav(db), onSinWebGL: () {}),
        uid: 'adm', db: db, tam: _web, textos: _textosPanel);
  });
  testWidgets('s3_panel_pedidos', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS3);
    await capturarVideo(t, 's3_panel_pedidos', AdminCiudadScreen(lavanderia: _lav(db), onSinWebGL: () {}),
        uid: 'adm', db: db, tam: _web, textos: [..._textosPanel, 'P0143', 'Luis Mamani'], accion: (t) async {
      await t.enterText(find.byType(TextField).first, 'Luis');
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s3_panel_resenas', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS3);
    await capturarVideo(t, 's3_panel_resenas', AdminCiudadScreen(lavanderia: _lav(db), onSinWebGL: () {}),
        uid: 'adm', db: db, tam: _web, textos: [..._textosPanel, 'Excelente', 'arrugada', '4.0'], accion: (t) async {
      await t.tap(find.text('Reseñas').last);
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s3_panel_obra', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS3);
    await capturarVideo(t, 's3_panel_obra', AdminCiudadScreen(lavanderia: _lav(db), onSinWebGL: () {}),
        uid: 'adm', db: db, tam: _web, textos: [..._textosPanel, 'Mario Paredes'], accion: (t) async {
      await t.tap(find.text('En obra').last);
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s3_avisos', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS3);
    await capturarVideo(t, 's3_avisos', AdminCiudadScreen(lavanderia: _lav(db), onSinWebGL: () {}),
        uid: 'adm', db: db, tam: _web, textos: [..._textosPanel, 'Ropa por recibir', 'quieren trabajar'],
        accion: (t) async {
      await t.tap(find.byTooltip('Avisos'));
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s3_panel_movil', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS3);
    await capturarVideo(t, 's3_panel_movil', const AdminHomeScreen(), uid: 'adm', db: db,
        tam: const Size(390, 2000),
        textos: ['Real Star', 'En cola', 'Lavando', 'Listos', 'Ingresos', 'Clientes', 'Ubicación',
          'Pedidos actuales', 'Reseñas de clientes', 'Excelente', 'arrugada', 'Editar', 'Servicios'],
        accion: (t) async { await pumpVarias(t, 6); });
  });
  testWidgets('s3_clientes', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS3);
    await capturarVideo(t, 's3_clientes', const HistorialClientesScreen(), uid: 'adm', db: db,
        textos: ['Clientes', 'Buscar', 'Ana Quispe', 'Luis Mamani', 'Rosa Choque', 'Carla Vargas']);
  });
  testWidgets('s3_clientes_detalle', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS3);
    await capturarVideo(t, 's3_clientes_detalle', const HistorialClientesScreen(), uid: 'adm', db: db,
        textos: ['Rosa Choque', 'Bs', 'P0139', 'pedido'], accion: (t) async {
      await t.tap(find.text('Rosa Choque').first);
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s3_editar', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS3);
    await capturarVideo(t, 's3_editar', const EditarLavanderiaScreen(), uid: 'adm', db: db,
        tam: const Size(1280, 3000),
        textos: ['Servicios y precios', 'Descripción de tu negocio', 'Lavado ecológico', 'Agregar foto',
          'Hora de apertura', 'Hora de cierre', 'Agregar servicio', 'Terno', 'Vestido', 'Edredón',
          '% por docena', '% máximo (tope)', 'Precio por kg (Bs, opcional)', 'Ofrezco recojo a domicilio',
          'Guardar cambios', 'Horario de atención', 'Color de tu app', '08:00', '19:00', 'Fotos del local']);
  });
  testWidgets('s3_nuevo_servicio', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS3);
    await capturarVideo(t, 's3_nuevo_servicio', const EditarLavanderiaScreen(), uid: 'adm', db: db,
        tam: _web, textos: ['Nuevo servicio', 'Nombre del servicio', 'Precio', 'Guardar', 'Cancelar'],
        accion: (t) async {
      final f = find.text('Agregar servicio');
      await t.ensureVisible(f); await pumpVarias(t, 2);
      await t.tap(f); await pumpVarias(t, 4);
    });
  });
  testWidgets('s3_servicio_invalido', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS3);
    await capturarVideo(t, 's3_servicio_invalido', const EditarLavanderiaScreen(), uid: 'adm', db: db,
        tam: _web, textos: ['Nuevo servicio', 'Escribe el nombre del servicio', 'Precio inválido', 'Guardar'],
        accion: (t) async {
      final f = find.text('Agregar servicio');
      await t.ensureVisible(f); await pumpVarias(t, 2);
      await t.tap(f); await pumpVarias(t, 4);
      final campos = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
      await t.enterText(campos.last, '-5');
      await t.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Guardar')));
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s3_guardado', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS3);
    await capturarVideo(t, 's3_guardado', const EditarLavanderiaScreen(), uid: 'adm', db: db,
        tam: _web, textos: ['Guardar cambios', 'Cambios guardados'], accion: (t) async {
      final f = find.text('Guardar cambios');
      await t.ensureVisible(f); await pumpVarias(t, 2);
      await t.tap(f); await pumpVarias(t, 3);
    });
  });
}
