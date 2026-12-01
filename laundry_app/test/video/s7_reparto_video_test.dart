// Capturas del video de defensa del Sprint 7 · Gestión de reparto a domicilio.
// VIDEO_DIR=/ruta flutter test test/video/s7_reparto_video_test.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/core/contrato/modelos/lavanderia.dart';
import 'package:laundry_app/core/contrato/modelos/pedido.dart';
import 'package:laundry_app/modulos/lavanderia/pantallas/editar_lavanderia_screen.dart';
import 'package:laundry_app/modulos/pedidos_cliente/pantallas/nuevo_pedido_screen.dart';
import 'package:laundry_app/modulos/pedidos_cliente/pantallas/seguimiento_pedido_screen.dart';
import 'package:laundry_app/modulos/reparto/pantallas/repartidor_home_screen.dart';
import 'package:laundry_app/modulos/reparto/pantallas/ruta_encargo_screen.dart';

import 'captura_video.dart';

Timestamp _hace(int h) => Timestamp.fromDate(DateTime.now().subtract(Duration(hours: h)));

Map<String, dynamic> _base(String cli, String nombre) => {
      'clienteId': cli, 'clienteNombre': nombre, 'lavanderiaId': 'lav1', 'lavanderiaNombre': 'Real Star',
      'prendas': {'Camisas / blusas': 4, 'Pantalones': 2}, 'tipoEntrega': 'recojoDomicilio',
      'costoPrendas': 40.0, 'costoEnvio': 10, 'direccionRecojo': 'Calle Belisario Salinas #455',
      'recojoLat': -16.5070, 'recojoLng': -68.1235, 'entregaCompletada': false,
    };

Future<dynamic> sembrarS7() async {
  final db = await sembrar();
  await db.collection('usuarios').doc('rep').update({'telefono': '75055555', 'disponibleEncargos': true});
  final p = db.collection('pedidos');
  // Encargo nuevo, sin repartidor (Disponibles).
  await p.doc('P0160').set({..._base('c7', 'Lucía Mendoza'), 'estado': 'recibido', 'creadoEn': _hace(0)});
  // Encargo del repartidor en curso.
  await p.doc('P0142').update({'repartidorUid': 'rep', 'etapaReparto': 'aceptado', 'estado': 'recibido', 'entregaCompletada': false,
    'repartidorLat': -16.5105, 'repartidorLng': -68.1268, 'repartidorTelefono': '75055555'});
  // Entregas hechas (Historial).
  for (final (i, h) in [30, 52, 75].indexed) {
    await p.doc('H00$i').set({..._base('c$i', 'Cliente $i'), 'estado': 'entregado', 'creadoEn': _hace(h),
      'repartidorUid': 'rep', 'repartidorNombre': 'Diego Mamani', 'etapaReparto': 'completada',
      'entregaCompletada': true, 'tieneComprobante': true});
  }
  // Pedido de cliente sin repartidor todavía.
  await p.doc('P0170').set({..._base('cli', 'Ana Quispe'), 'estado': 'recibido', 'creadoEn': _hace(0)});
  return db;
}

Pedido _ped(String id, Map<String, dynamic> extra) => Pedido.fromMap(id, {..._base('c7', 'Lucía Mendoza'),
  'creadoEn': _hace(0), ...extra});

Lavanderia _lavSinRecojo() => Lavanderia.fromMap('lav3', {
      'nombre': 'Lavandería Burbujas', 'direccion': 'San Pedro, La Paz', 'lat': -16.504, 'lng': -68.1365,
      'activo': true, 'precios': {'Camisas / blusas': 5, 'Pantalones': 7}, 'entregaDomicilio': false,
    });

void main() {
  setUpAll(cargarFuentesVideo);
  final skip = sinCarpetaVideo;

  testWidgets('s7_tarifa', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS7);
    await capturarVideo(t, 's7_tarifa', const EditarLavanderiaScreen(), uid: 'adm', db: db,
        tam: const Size(1280, 3000),
        textos: ['Ofrezco recojo a domicilio', 'Costo del recojo', 'Bs extra por cada km', 'Guardar cambios']);
  });
  testWidgets('s7_sin_recojo', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS7);
    await capturarVideo(t, 's7_sin_recojo', NuevoPedidoScreen(lavanderia: _lavSinRecojo()), uid: 'cli', db: db,
        tam: const Size(390, 1300),
        textos: ['¿Cómo prefieres tu entrega?', 'Yo llevo mis prendas', 'Recojo a domicilio', 'aún no ofrece recojo']);
  });
  testWidgets('s7_disponibles', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS7);
    await capturarVideo(t, 's7_disponibles', const RepartidorHomeScreen(), uid: 'rep', db: db,
        textos: ['Hola', 'Disponible para encargos', 'Disponibles', 'En curso', 'Historial', 'Lucía', 'Ver recorrido',
          'Aceptar', 'Bs', '¡Nuevo encargo cerca!', 'Ver en el mapa', 'Después'], accion: (t) async {
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s7_lista', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS7);
    await capturarVideo(t, 's7_lista', const RepartidorHomeScreen(), uid: 'rep', db: db,
        textos: ['Disponible para encargos', 'Disponibles', 'En curso', 'Historial', 'Lucía', 'Ver recorrido',
          'Aceptar', 'Belisario'], accion: (t) async {
      final d = find.text('Después');
      if (d.evaluate().isNotEmpty) { await t.tap(d.first); await pumpVarias(t, 4); }
    });
  });
  testWidgets('s7_no_disponible', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS7);
    await capturarVideo(t, 's7_no_disponible', const RepartidorHomeScreen(), uid: 'rep', db: db,
        textos: ['No disponible', 'Estás como'], accion: (t) async {
      final d = find.text('Después');
      if (d.evaluate().isNotEmpty) { await t.tap(d.first); await pumpVarias(t, 4); }
      await t.tap(find.byType(Switch).first);
      await pumpVarias(t, 4);
    });
  });
  testWidgets('s7_ver_mapa', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS7);
    await capturarVideo(t, 's7_ver_mapa', RutaEncargoScreen(pedido: _ped('P0160', {'estado': 'recibido'})),
        uid: 'rep', db: db, tam: const Size(390, 1000),
        textos: ['Aceptar encargo', 'No me conviene este encargo', 'km aprox', 'Ganas por este encargo', 'Lucía', 'Etapa 1 de 4']);
  });
  testWidgets('s7_en_curso', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS7);
    await capturarVideo(t, 's7_en_curso', const RepartidorHomeScreen(), uid: 'rep', db: db, tam: const Size(390, 1100),
        textos: ['En curso', 'Ya recogí la ropa', 'Navegar al destino', 'Ver mapa: dónde estoy', 'Ana Quispe', 'Ve a la casa'],
        accion: (t) async {
      final d = find.text('Después');
      if (d.evaluate().isNotEmpty) { await t.tap(d.first); await pumpVarias(t, 4); }
      await t.tap(find.text('En curso').first);
      await pumpVarias(t, 6);
    });
  });
  testWidgets('s7_ruta_devolviendo', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS7);
    await t.runAsync(() => db.collection('pedidos').doc('P0142').update({'etapaReparto': 'devolviendo', 'estado': 'listo'}));
    await capturarVideo(t, 's7_ruta_devolviendo',
        RutaEncargoScreen(pedido: _ped('P0142', {'estado': 'listo', 'repartidorUid': 'rep', 'etapaReparto': 'devolviendo'}), enCurso: true),
        uid: 'rep', db: db, tam: const Size(390, 1000),
        textos: ['Entrega completada', 'Foto comprobante', 'Obligatoria', 'Etapa 4 de 4', 'Maps']);
  });
  testWidgets('s7_ruta_recogido', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS7);
    await t.runAsync(() => db.collection('pedidos').doc('P0142').update({'etapaReparto': 'recogido', 'estado': 'recibido'}));
    await capturarVideo(t, 's7_ruta_recogido',
        RutaEncargoScreen(pedido: _ped('P0142', {'estado': 'recibido', 'repartidorUid': 'rep', 'etapaReparto': 'recogido'}), enCurso: true),
        uid: 'rep', db: db, tam: const Size(390, 1000),
        textos: ['Dejé la ropa en la lavandería', 'Maps', 'Etapa 2 de 4', 'Lleva la ropa a la lavandería', 'Ganas por este encargo']);
  });
  testWidgets('s7_sin_gps', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS7);
    gpsActivoVideo = false;
    await capturarVideo(t, 's7_sin_gps',
        RutaEncargoScreen(pedido: _ped('P0142', {'estado': 'recibido', 'repartidorUid': 'rep', 'etapaReparto': 'aceptado'}), enCurso: true),
        uid: 'rep', db: db, tam: const Size(390, 1000), textos: ['Activa la ubicación', 'Ya recogí la ropa', 'km']);
    gpsActivoVideo = true;
  });
  testWidgets('s7_historial', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS7);
    await capturarVideo(t, 's7_historial', const RepartidorHomeScreen(), uid: 'rep', db: db,
        textos: ['Historial', 'Cliente 0', 'Cliente 1', 'Bs'], accion: (t) async {
      final d = find.text('Después');
      if (d.evaluate().isNotEmpty) { await t.tap(d.first); await pumpVarias(t, 4); }
      await t.tap(find.text('Historial').first);
      await pumpVarias(t, 6);
    });
  });
  testWidgets('s7_buscando', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS7);
    await capturarVideo(t, 's7_buscando', const SeguimientoPedidoScreen(pedidoId: 'P0170'), uid: 'cli', db: db,
        tam: const Size(390, 900), textos: ['Buscando repartidor', 'Tu pedido']);
  });
}
