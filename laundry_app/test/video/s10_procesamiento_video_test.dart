// Capturas del video de defensa del Sprint 10 · Procesamiento de pedidos en la lavandería.
// VIDEO_DIR=/ruta flutter test test/video/s10_procesamiento_video_test.dart
//
// La IA de prendas no corre en la VM de pruebas (no hay runtime de TFLite):
// las predicciones de abajo son las que dio el modelo real
// assets/models/prendas_mobilenetv2.tflite sobre esas mismas fotos del
// conjunto de prueba (ia-prendas/datos/final/test), corrido con ai-edge-litert.
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/core/contrato/modelos/lavanderia.dart';
import 'package:laundry_app/core/contrato/modelos/pedido.dart';
import 'package:laundry_app/core/ia/clasificador_prendas.dart';
import 'package:laundry_app/modulos/procesamiento/pantallas/employee_home_screen.dart';
import 'package:laundry_app/modulos/procesamiento/pantallas/pedido_presencial_screen.dart';
import 'package:laundry_app/modulos/procesamiento/pantallas/registrar_prendas_screen.dart';

import 'captura_video.dart';

final _home = Platform.environment['HOME'];
final _test = '$_home/lavanderia-app/ia-prendas/datos/final/test';
final _fotos = [
  ('$_test/camisa/cd_005d3a4d-b8cc-4f14-a288-8065ab797974.jpg', [('camisa', 0.999), ('polera', 0.001), ('vestido', 0.0)]),
  ('$_test/jeans/cd_1559340f-aa0c-409a-8ac2-fc7e1a5b6c22.jpg', [('jeans', 0.998), ('pantalon', 0.002), ('short', 0.0)]),
  ('$_test/polera/cd_03a33083-e7bf-414d-bd35-c56273ae779c.jpg', [('camisa', 0.7), ('polera', 0.292), ('vestido', 0.003)]),
];

Map<String, dynamic> _cambio(String estado, int h, String quien) => {
      'estado': estado, 'fecha': Timestamp.fromDate(DateTime.now().subtract(Duration(hours: h))),
      'porUid': 'emp', 'porNombre': quien,
    };

Future<dynamic> sembrarS10() async {
  final db = await sembrar();
  Timestamp hace(int h) => Timestamp.fromDate(DateTime.now().subtract(Duration(hours: h)));
  final p = db.collection('pedidos');
  await p.doc('P0142').update({
    'creadoEn': hace(6), 'precioConfirmado': true, 'etapaReparto': 'enLavanderia',
    'historialEstados': [_cambio('recibido', 6, 'Juan Choque (empleado)'), _cambio('enProceso', 2, 'Juan Choque (empleado)')],
  });
  await p.doc('P0139').update({
    'creadoEn': hace(9), 'repartidorUid': 'rep', 'repartidorNombre': 'Diego Mamani', 'etapaReparto': 'enLavanderia', 'precioConfirmado': true,
    'historialEstados': [_cambio('recibido', 9, 'Juan Choque (empleado)'), _cambio('enProceso', 7, 'Juan Choque (empleado)'),
      _cambio('listo', 5, 'Rosa Salazar (admin)')],
  });
  await p.doc('P0131').set({
    'clienteId': 'c5', 'clienteNombre': 'Mario Flores', 'lavanderiaId': 'lav1', 'lavanderiaNombre': 'Real Star',
    'prendas': {'Camisas / blusas': 2}, 'estado': 'recibido', 'tipoEntrega': 'clienteLleva',
    'costoPrendas': 30, 'costoEnvio': 0, 'creadoEn': hace(30), 'ropaRecibidaEn': hace(29), 'ropaRecibidaPor': 'emp',
    'presencial': true, 'clienteCi': '4567890',
  });
  return db;
}

const _alto = Size(390, 1500);

Future<void> _tocar(WidgetTester t, Finder f) async {
  await t.ensureVisible(f.first);
  await pumpVarias(t, 2);
  await t.tap(f.first);
  await pumpVarias(t, 6);
}

Future<void> _filtro(WidgetTester t, String nombre) async {
  // Los filtros van en una fila deslizable y llevan el número pegado («Todos 6»):
  // primero se desliza la fila hasta que el chip quede a la vista.
  final f = find.textContaining(nombre).last;
  await t.ensureVisible(f);
  await pumpVarias(t, 3);
  await t.tap(f);
  await pumpVarias(t, 6);
}

void main() {
  setUpAll(cargarFuentesVideo);
  final skip = sinCarpetaVideo;
  const filtros = ['Por recibir', 'En cola', 'Lavando', 'Listos', 'Más de 24 h', 'Todos'];

  testWidgets('s10_cola', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS10);
    await capturarVideo(t, 's10_cola', const EmployeeHomeScreen(), uid: 'emp', db: db, tam: _alto,
        textos: [...filtros, 'Buscar por código o cliente', 'Recibí la ropa del cliente', 'Esperando que el repartidor',
          'Luis Mamani', 'Carla Vargas', 'más de 24']);
  });
  testWidgets('s10_todos', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS10);
    await capturarVideo(t, 's10_todos', const EmployeeHomeScreen(), uid: 'emp', db: db, tam: _alto,
        textos: [...filtros, 'Marcar lista', 'Listo: el repartidor', 'Registrar prendas', 'Mario Flores', 'Ana Quispe',
          'Rosa Choque'], accion: (t) async {
      await _filtro(t, 'Todos');
    });
  });
  testWidgets('s10_atrasados', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS10);
    await capturarVideo(t, 's10_atrasados', const EmployeeHomeScreen(), uid: 'emp', db: db, tam: _alto,
        textos: ['Más de 24 h', 'Mario Flores'], accion: (t) async {
      await _filtro(t, 'Más de 24 h');
    });
  });
  testWidgets('s10_buscar', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS10);
    await capturarVideo(t, 's10_buscar', const EmployeeHomeScreen(), uid: 'emp', db: db, tam: _alto,
        textos: ['Luis', 'Luis Mamani', 'Todos'], accion: (t) async {
      await _filtro(t, 'Todos');
      await t.enterText(find.byType(TextField).first, 'Luis');
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s10_detalle', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS10);
    await capturarVideo(t, 's10_detalle', const EmployeeHomeScreen(), uid: 'emp', db: db, tam: _alto,
        textos: ['Historial', 'Recibido', 'Listo', 'Rosa Salazar (admin)', 'Juan Choque (empleado)'], accion: (t) async {
      await _filtro(t, 'Todos');
      await _tocar(t, find.textContaining('Historial (3)'));
    });
  });
  testWidgets('s10_presencial_nuevo', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS10);
    await capturarVideo(t, 's10_presencial_nuevo', const PedidoPresencialScreen(), uid: 'emp', db: db, tam: _alto,
        textos: ['Buscar al cliente', 'Carnet (CI) o correo', 'Buscar', 'No se encontró', 'Registrar cliente nuevo',
          'Ese carnet'], accion: (t) async {
      await t.enterText(find.byKey(const Key('presencial-buscar')), '8123456 LP');
      await _tocar(t, find.text('Buscar'));
    });
  });
  testWidgets('s10_presencial_form', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS10);
    await capturarVideo(t, 's10_presencial_form', const PedidoPresencialScreen(), uid: 'emp', db: db, tam: _alto,
        textos: ['Cliente nuevo', 'Nombre y apellido', 'Carnet (CI)', 'Celular (opcional)'], accion: (t) async {
      await t.enterText(find.byKey(const Key('presencial-buscar')), '8123456 LP');
      await _tocar(t, find.text('Buscar'));
      await _tocar(t, find.byKey(const Key('presencial-registrar-nuevo')));
      await t.enterText(find.byKey(const Key('presencial-nuevo-nombre')), 'Pedro Limachi');
      await pumpVarias(t, 2);
    });
  });
  testWidgets('s10_presencial_encontrado', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS10);
    await capturarVideo(t, 's10_presencial_encontrado', const PedidoPresencialScreen(), uid: 'emp', db: db, tam: _alto,
        textos: ['Cliente encontrado', 'Ana Quispe', 'Notas (opcional)', 'Crear pedido y registrar prendas'], accion: (t) async {
      await t.enterText(find.byKey(const Key('presencial-buscar')), 'ana@correo.com');
      await _tocar(t, find.text('Buscar'));
    });
  });

  Future<void> prendas(WidgetTester t, String nombre, int fotos, List<String> textos,
      [Future<void> Function(WidgetTester)? mas]) async {
    final db = await t.runAsync(sembrarS10);
    final snap = await t.runAsync(() => db.collection('pedidos').doc('P0143').update({'ropaRecibidaEn': null}).then(
        (_) => db.collection('pedidos').doc('P0143').get()));
    final ped = Pedido.fromMap('P0143', snap!.data()!);
    final lsnap = await t.runAsync(() => db.collection('lavanderias').doc('lav1').get());
    final lav = Lavanderia.fromMap('lav1', lsnap!.data()!);
    final bytes = await t.runAsync(() => Future.wait([for (final f in _fotos) File(f.$1).readAsBytes()]));
    var i = 0;
    await capturarVideo(t, nombre,
        RegistrarPrendasScreen(
          pedido: ped, lavanderia: lav,
          selectorFoto: (_) async => Uint8List.fromList(bytes![i % bytes.length]),
          clasificador: (_) async => [for (final (c, p) in _fotos[i++ % _fotos.length].$2) PrediccionPrenda(c, p)],
        ),
        uid: 'emp', db: db, tam: _alto, textos: textos, accion: (t) async {
      for (var k = 0; k < fotos; k++) {
        await _tocar(t, find.text('Contar con IA'));
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
        await pumpVarias(t, 4);
      }
      if (mas != null) await mas(t);
    });
  }

  testWidgets('s10_prendas_vacia', skip: skip, (t) async {
    await prendas(t, 's10_prendas_vacia', 0, ['Recepción', 'Contar con IA', 'Agregar prenda a mano', 'Confirmar recepción',
      'Sin prendas todavía', 'Lo trae el cliente']);
  });
  testWidgets('s10_prendas_ia', skip: skip, (t) async {
    await prendas(t, 's10_prendas_ia', 3, ['Confianza', 'No estoy segura, ¿qué prenda es?', 'Contada', 'Confirmar recepción',
      'Tu conteo', 'Parece']);
  });
}
