// Capturas del video de defensa del Sprint 4 · Gestión de personal y empleo.
// VIDEO_DIR=/ruta flutter test test/video/s4_personal_video_test.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/modulos/personal/pantallas/admin_empleados_screen.dart';
import 'package:laundry_app/modulos/personal/pantallas/convocatorias_empleado_screen.dart';
import 'package:laundry_app/modulos/personal/pantallas/mi_actividad_screen.dart';
import 'package:laundry_app/modulos/personal/pantallas/perfil_empleado_screen.dart';
import 'package:laundry_app/modulos/personal/pantallas/postular_empleado_screen.dart';
import 'package:laundry_app/modulos/personal/pantallas/trabajar_screen.dart';

import 'captura_video.dart';

Future<dynamic> sembrarS4({bool yaPostulo = false}) async {
  final db = await sembrar();
  Timestamp hace(int h) => Timestamp.fromDate(DateTime.now().subtract(Duration(hours: h)));
  final u = db.collection('usuarios');
  await u.doc('emp').update({'salarioEmpleado': 2500, 'telefono': '72011111'});
  await u.doc('emp2').set({
    'nombre': 'Carla Rojas', 'email': 'carla@correo.com', 'role': 'empleado', 'lavanderiaId': 'lav1',
    'actividad': 'recepcion', 'salarioEmpleado': 2300, 'telefono': '72022222',
  });
  await u.doc('bolsa1').set({
    'nombre': 'Ana Flores', 'nombres': 'Ana', 'apellidos': 'Flores', 'email': 'ana.f@correo.com',
    'role': 'empleado', 'lavanderiaId': null, 'telefono': '73033333',
    'bioEmpleado': '3 años planchando y atendiendo clientes. Disponible tiempo completo.',
    'direccion': 'Miraflores, La Paz', 'cvNombre': 'CV_Ana_Flores.pdf',
  });
  await db.collection('solicitudes_empleado').doc('post1').set({
    'uid': 'post1', 'nombre': 'Marco Huanca', 'lavanderiaId': 'lav1', 'estado': 'pendiente',
    'telefono': '71111111', 'direccion': 'Sopocachi', 'edad': 24, 'ci': '6543210',
    'cvNombre': 'CV_Marco.pdf', 'creadoEn': hace(3),
  });
  await db.collection('convocatorias').doc('conv2').set({
    'lavanderiaId': 'lav2', 'lavanderiaNombre': 'Eco-Lujo · Miraflores', 'puesto': 'Planchador',
    'salario': 2200, 'horario': 'Lun–Vie 9–18', 'descripcion': 'Planchado a vapor y doblado.',
    'abierta': true, 'creadoEn': hace(10),
  });
  await db.collection('convocatorias').doc('conv1').collection('postulantes').doc('pos9').set({
    'nombre': 'Luis Quispe', 'telefono': '74044444', 'mensaje': 'Tengo experiencia con lavadoras industriales.',
    'fecha': hace(2),
  });
  if (yaPostulo) {
    await db.collection('convocatorias').doc('conv1').collection('postulantes').doc('bolsa1').set({
      'nombre': 'Ana Flores', 'telefono': '73033333', 'mensaje': '', 'fecha': hace(1),
    });
  }
  return db;
}

const _web = Size(1280, 820);
const _tabs = ['Mi equipo', 'Postulantes', 'Disponibles', 'Convocatorias'];

Future<void> _tab(WidgetTester t, String s) async {
  await t.tap(find.text(s).first);
  await pumpVarias(t, 4);
}

void main() {
  setUpAll(cargarFuentesVideo);
  final skip = sinCarpetaVideo;

  testWidgets('s4_equipo', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS4);
    await capturarVideo(t, 's4_equipo', const AdminEmpleadosScreen(), uid: 'adm', db: db, tam: _web,
        textos: [..._tabs, 'Juan Choque', 'Carla Rojas', 'Ver perfil', 'Llamar', 'Salario', 'Planilla', 'Bs 4']);
  });
  testWidgets('s4_salario', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS4);
    await capturarVideo(t, 's4_salario', const AdminEmpleadosScreen(), uid: 'adm', db: db, tam: _web,
        textos: ['Salario de', 'Salario mensual (Bs)', 'Guardar', 'Cancelar'], accion: (t) async {
      await t.tap(find.text('Salario').first);
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s4_despedir', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS4);
    await capturarVideo(t, 's4_despedir', const AdminEmpleadosScreen(), uid: 'adm', db: db, tam: _web,
        textos: ['¿Despedir empleado?', 'Despedir', 'Cancelar'], accion: (t) async {
      await t.tap(find.byType(PopupMenuButton<String>).first);
      await pumpVarias(t, 3);
      await t.tap(find.text('Despedir').last);
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s4_postulantes', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS4);
    await capturarVideo(t, 's4_postulantes', const AdminEmpleadosScreen(), uid: 'adm', db: db, tam: _web,
        textos: [..._tabs, 'Marco Huanca', 'Ver CV', 'Rechazar', 'Aprobar', 'Ver perfil'], accion: (t) async {
      await _tab(t, 'Postulantes');
    });
  });
  testWidgets('s4_aprobar', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS4);
    await capturarVideo(t, 's4_aprobar', const AdminEmpleadosScreen(), uid: 'adm', db: db, tam: _web,
        textos: ['Contratar a', 'Salario mensual (Bs)', 'Contratar', 'Cancelar'], accion: (t) async {
      await _tab(t, 'Postulantes');
      await t.tap(find.text('Aprobar').first);
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s4_disponibles', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS4);
    await capturarVideo(t, 's4_disponibles', const AdminEmpleadosScreen(), uid: 'adm', db: db, tam: _web,
        textos: [..._tabs, 'Ana Flores', '3 años planchando', 'Ver perfil', 'Contratar', 'Llamar'], accion: (t) async {
      await _tab(t, 'Disponibles');
    });
  });
  testWidgets('s4_convocatorias', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS4);
    await capturarVideo(t, 's4_convocatorias', const AdminEmpleadosScreen(), uid: 'adm', db: db, tam: _web,
        textos: [..._tabs, 'Empleado de lavado', 'Bs 2500', 'Luis Quispe', 'Contratar', 'Cerrar convocatoria', 'Convocatoria'],
        accion: (t) async { await _tab(t, 'Convocatorias'); });
  });
  testWidgets('s4_nueva_conv', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS4);
    await capturarVideo(t, 's4_nueva_conv', const AdminEmpleadosScreen(), uid: 'adm', db: db, tam: _web,
        textos: ['Nueva convocatoria', 'Puesto (ej: Empleado de lavado)', 'Salario ofrecido (Bs/mes)',
          'Horario (ej:', 'Descripción del puesto', 'Publicar'], accion: (t) async {
      await _tab(t, 'Convocatorias');
      await t.tap(find.text('Convocatoria').last);
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s4_conv_empleado', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS4);
    await capturarVideo(t, 's4_conv_empleado', const ConvocatoriasEmpleadoScreen(), uid: 'bolsa1', db: db,
        textos: ['Convocatorias', 'Buscar por zona o puesto', 'Todas', 'Planchado', 'Empleado de lavado', 'Planchador', 'Postular']);
  });
  testWidgets('s4_postular', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS4);
    await capturarVideo(t, 's4_postular', const ConvocatoriasEmpleadoScreen(), uid: 'bolsa1', db: db,
        textos: ['Postular a', 'Mensaje para el admin (opcional)', 'Postular', 'Cancelar'], accion: (t) async {
      await t.tap(find.text('Postular').first);
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s4_ya_postulaste', skip: skip, (t) async {
    final db = await t.runAsync(() => sembrarS4(yaPostulo: true));
    await capturarVideo(t, 's4_ya_postulaste', const ConvocatoriasEmpleadoScreen(), uid: 'bolsa1', db: db,
        textos: ['Ya postulaste', 'Empleado de lavado', 'Planchador']);
  });
  testWidgets('s4_perfil', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS4);
    await capturarVideo(t, 's4_perfil', const PerfilEmpleadoScreen(), uid: 'bolsa1', db: db,
        tam: const Size(390, 1250),
        textos: ['Mi perfil', 'Agregar foto', 'Fecha de nacimiento', 'Teléfono de contacto', 'Dónde vives',
          'Busco trabajo (visible para admins)', 'Subir CV', 'CV_Ana', 'Guardar perfil']);
  });
  testWidgets('s4_actividad', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS4);
    await capturarVideo(t, 's4_actividad', const MiActividadScreen(), uid: 'emp', db: db,
        textos: ['Mi actividad', '¿Qué estás haciendo ahora?', 'Descansando', 'En recepción', 'Lavando']);
  });
  testWidgets('s4_trabajar', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS4);
    await capturarVideo(t, 's4_trabajar', const TrabajarScreen(), uid: 'cli', db: db,
        textos: ['¿Cómo quieres trabajar?', 'Trabajar como empleado', 'Repartir pedidos', 'Registrar mi lavandería']);
  });
  testWidgets('s4_postular_cliente', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS4);
    await capturarVideo(t, 's4_postular_cliente', const PostularEmpleadoScreen(), uid: 'cli', db: db,
        tam: const Size(390, 1000),
        textos: ['Trabajar como empleado', 'carnet', 'Carnet', 'selfie', 'Selfie', 'Verificar', 'identidad']);
  });
}
