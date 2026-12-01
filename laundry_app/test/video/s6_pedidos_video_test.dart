// Capturas del video de defensa del Sprint 6 · Gestión de pedidos del cliente.
// VIDEO_DIR=/ruta flutter test test/video/s6_pedidos_video_test.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/core/contrato/modelos/lavanderia.dart';
import 'package:laundry_app/core/contrato/modelos/pedido.dart';
import 'package:laundry_app/modulos/pedidos_cliente/pantallas/comprobante_screen.dart';
import 'package:laundry_app/modulos/pedidos_cliente/pantallas/historial_pedidos_screen.dart';
import 'package:laundry_app/modulos/pedidos_cliente/pantallas/notificaciones_screen.dart';
import 'package:laundry_app/modulos/pedidos_cliente/pantallas/nuevo_pedido_screen.dart';
import 'package:laundry_app/modulos/pedidos_cliente/pantallas/seguimiento_pedido_screen.dart';
import 'package:laundry_app/modulos/procesamiento/pantallas/registrar_prendas_screen.dart';
import 'package:latlong2/latlong.dart';

import 'captura_video.dart';

final _precios = {'Camisas / blusas': 6, 'Pantalones': 8, 'Chompas': 9, 'Trajes (por pieza)': 35, 'Edredones / cobijas': 40};

Lavanderia _lav() => Lavanderia.fromMap('lav1', {
      'nombre': 'Real Star', 'direccion': 'Sopocachi, La Paz', 'lat': -16.512, 'lng': -68.128,
      'activo': true, 'precioKg': 12, 'precios': _precios, 'entregaDomicilio': true,
      'costoEnvio': 8, 'costoKmExtra': 2, 'descuentoPorDocena': 10, 'descuentoMaximoPorcentaje': 25,
      'servicios': ['Lavado', 'Planchado'],
    });

Future<dynamic> sembrarS6() async {
  final db = await sembrar();
  Timestamp hace(int h) => Timestamp.fromDate(DateTime.now().subtract(Duration(hours: h)));
  await db.collection('lavanderias').doc('lav1').update({'precios': _precios});
  await db.collection('usuarios').doc('rep').update({'telefono': '75055555'});
  await db.collection('pedidos').doc('P0142').update({
    'estado': 'enProceso', 'etapaReparto': 'enLavanderia', 'ropaRecibida': true,
    'repartidorTelefono': '75055555', 'repartidorLat': -16.5105, 'repartidorLng': -68.1268,
    'historialEstados': [
      {'estado': 'recibido', 'fecha': hace(5)}, {'estado': 'enProceso', 'fecha': hace(1)},
    ],
  });
  final p = db.collection('pedidos');
  await p.doc('P0150').set({
    'clienteId': 'cli', 'clienteNombre': 'Ana Quispe', 'lavanderiaId': 'lav1', 'lavanderiaNombre': 'Real Star',
    'prendas': {'Camisas / blusas': 5, 'Pantalones': 3}, 'estado': 'recibido', 'tipoEntrega': 'recojoDomicilio',
    'costoPrendas': 54.0, 'costoEnvio': 8, 'creadoEn': hace(0), 'direccionRecojo': 'Av. 20 de Octubre #123',
    'recojoLat': -16.5095, 'recojoLng': -68.1265, 'repartidorUid': 'rep', 'repartidorNombre': 'Diego Mamani',
    'repartidorTelefono': '75055555', 'etapaReparto': 'aceptado', 'repartidorLat': -16.5118, 'repartidorLng': -68.1250,
  });
  await p.doc('P0120').set({
    'clienteId': 'cli', 'clienteNombre': 'Ana Quispe', 'lavanderiaId': 'lav1', 'lavanderiaNombre': 'Real Star',
    'prendas': {'Camisas / blusas': 6, 'Pantalones': 4, 'Trajes (por pieza)': 1}, 'estado': 'entregado',
    'tipoEntrega': 'recojoDomicilio', 'costoPrendas': 103.0, 'costoEnvio': 8, 'creadoEn': hace(80),
    'entregaCompletada': true, 'tieneComprobante': true, 'repartidorUid': 'rep', 'repartidorNombre': 'Diego Mamani',
  });
  await p.doc('P0098').set({
    'clienteId': 'cli', 'clienteNombre': 'Ana Quispe', 'lavanderiaId': 'lav2', 'lavanderiaNombre': 'Eco-Lujo',
    'prendas': {'Chompas': 3}, 'estado': 'entregado', 'tipoEntrega': 'clienteLleva', 'costoPrendas': 27.0,
    'costoEnvio': 0, 'creadoEn': hace(400), 'calificacionLavanderia': 5,
  });
  return db;
}

Future<void> _mas(WidgetTester t, String prenda, int n) async {
  final fila = find.ancestor(of: find.text(prenda), matching: find.byType(Row)).first;
  final mas = find.descendant(of: fila, matching: find.byIcon(Icons.add_rounded));
  for (var i = 0; i < n; i++) {
    await t.tap(mas.first, warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUpAll(cargarFuentesVideo);
  final skip = sinCarpetaVideo;
  const tam = Size(390, 1700);
  const textosNuevo = ['Realizar pedido', 'Ropa regular', 'Por kilo', 'Por pieza', 'Camisas / blusas', 'Pantalones',
    'Prendas delicadas (por pieza)', 'Trajes', 'Contar mis prendas con fotos (IA)', '¿Cómo prefieres tu entrega?',
    'Yo llevo mis prendas', 'Recojo a domicilio', 'Calle, número y zona', 'descuento', 'Total', 'Confirmar pedido', 'envío'];

  testWidgets('s6_nuevo', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS6);
    await capturarVideo(t, 's6_nuevo', NuevoPedidoScreen(lavanderia: _lav()), uid: 'cli', db: db, tam: tam,
        textos: textosNuevo);
  });
  testWidgets('s6_nuevo_lleno', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS6);
    await capturarVideo(t, 's6_nuevo_lleno',
        NuevoPedidoScreen(lavanderia: _lav(), puntoInicial: const LatLng(-16.5095, -68.1265),
            direccionInicial: 'Av. 20 de Octubre #123, Sopocachi'),
        uid: 'cli', db: db, tam: tam, textos: textosNuevo, accion: (t) async {
      await _mas(t, 'Camisas / blusas', 8);
      await _mas(t, 'Pantalones', 6);
      await _mas(t, 'Trajes (por pieza)', 1);
      await pumpVarias(t, 2);
      final r = find.text('Recojo a domicilio');
      await t.ensureVisible(r); await t.tap(r);
      await pumpVarias(t, 6);
      await t.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await pumpVarias(t, 2);
    });
  });
  testWidgets('s6_sin_prendas', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS6);
    await capturarVideo(t, 's6_sin_prendas', NuevoPedidoScreen(lavanderia: _lav()), uid: 'cli', db: db, tam: tam,
        textos: ['Agrega al menos una prenda', 'Confirmar pedido'], accion: (t) async {
      final c = find.text('Confirmar pedido');
      await t.ensureVisible(c); await pumpVarias(t, 2);
      await t.tap(c); await t.pump(const Duration(milliseconds: 300));
    });
  });
  testWidgets('s6_ia', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS6);
    await capturarVideo(t, 's6_ia', const RegistrarPrendasScreen(), uid: 'cli', db: db,
        textos: ['Identificar', 'foto', 'Usar este conteo', 'Cámara', 'Galería']);
  });
  testWidgets('s6_seguimiento', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS6);
    await capturarVideo(t, 's6_seguimiento', const SeguimientoPedidoScreen(pedidoId: 'P0142'), uid: 'cli', db: db,
        tam: const Size(390, 1500),
        textos: ['Tu pedido', 'Repartidor', 'Recog', 'lavandería', 'Lavando', 'Listo', 'Entregado', 'Llamar',
          'Camisas', 'Total', 'Diego']);
  });
  testWidgets('s6_seguimiento_mapa', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS6);
    await capturarVideo(t, 's6_seguimiento_mapa', const SeguimientoPedidoScreen(pedidoId: 'P0150'), uid: 'cli', db: db,
        tam: const Size(390, 1500),
        textos: ['Tu pedido', 'Repartidor asignado', 'Ropa recogida', 'Recibida', 'Lavando', 'Lista', 'Entregada',
          'Diego', 'tooltip:Llamar al repartidor']);
  });
  testWidgets('s6_historial', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS6);
    await capturarVideo(t, 's6_historial', const HistorialPedidosScreen(), uid: 'cli', db: db,
        textos: ['Mis pedidos', 'Real Star', 'Eco-Lujo', 'Toca para calificarlo', 'Entregado', 'Bs']);
  });
  testWidgets('s6_historial_hoja', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS6);
    await capturarVideo(t, 's6_historial_hoja', const HistorialPedidosScreen(), uid: 'cli', db: db,
        tam: const Size(390, 1000),
        textos: ['Calificar', 'Ver foto de la entrega', 'Ver comprobante', 'Repetir pedido', 'Seguir mi pedido'],
        accion: (t) async {
      await t.tap(find.textContaining('Toca para calificarlo').first);
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s6_calificar', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS6);
    await capturarVideo(t, 's6_calificar', const HistorialPedidosScreen(), uid: 'cli', db: db,
        tam: const Size(390, 1000),
        textos: ['Califica tu pedido', 'Comentario (opcional)', 'Enviar', 'Cancelar'], accion: (t) async {
      await t.tap(find.textContaining('Toca para calificarlo').first);
      await pumpVarias(t, 4);
      final c = find.text('Calificar').last;
      await t.ensureVisible(c); await t.tap(c);
      await pumpVarias(t, 4);
      final estrellas = find.byIcon(Icons.star_border_rounded);
      if (estrellas.evaluate().length >= 4) { await t.tap(estrellas.at(3)); await pumpVarias(t, 2); }
    });
  });
  testWidgets('s6_comprobante', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS6);
    final ped = Pedido.fromMap('P0120', {
      'clienteId': 'cli', 'clienteNombre': 'Ana Quispe', 'lavanderiaId': 'lav1', 'lavanderiaNombre': 'Real Star',
      'prendas': {'Camisas / blusas': 6, 'Pantalones': 4, 'Trajes (por pieza)': 1}, 'estado': 'entregado',
      'tipoEntrega': 'recojoDomicilio', 'costoPrendas': 103.0, 'costoEnvio': 8,
      'creadoEn': Timestamp.fromDate(DateTime.now().subtract(const Duration(days: 3))),
    });
    await capturarVideo(t, 's6_comprobante', ComprobanteScreen(pedido: ped), uid: 'cli', db: db,
        textos: ['Comprobante', 'Real Star', 'Prendas', 'Envío', 'Total', 'Compartir', 'Descargar PDF']);
  });
  testWidgets('s6_notificaciones', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS6);
    await capturarVideo(t, 's6_notificaciones', const NotificacionesScreen(), uid: 'cli', db: db,
        textos: ['Notificaciones', 'Cambios de estado del pedido', 'Tu pedido', 'está']);
  });
}
