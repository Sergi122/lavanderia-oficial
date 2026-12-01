// Capturas del video de defensa del Sprint 2 · Localización de lavanderías.
// VIDEO_DIR=/ruta flutter test test/video/s2_localizacion_video_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/modulos/localizacion/pantallas/client_home_screen.dart';
import 'package:laundry_app/modulos/localizacion/pantallas/landing_screen.dart';
import 'package:laundry_app/modulos/localizacion/pantallas/mapa_lavanderias_screen.dart';
import 'package:laundry_app/modulos/localizacion/pantallas/marcar_casa_screen.dart';
import 'package:laundry_app/modulos/pedidos_cliente/pantallas/realizar_pedido_screen.dart';

import 'captura_video.dart';

/// Banco de mockups + 3 lavanderías más en La Paz y reseñas de Real Star.
Future<dynamic> sembrarS2() async {
  final db = await sembrar();
  final l = db.collection('lavanderias');
  await l.doc('lav1').update({
    'horarioAtencion': {'dias': [1, 2, 3, 4, 5, 6], 'horaApertura': '08:00', 'horaCierre': '19:00'},
    'telefono': '72012345',
  });
  await l.doc('lav2').set({
    'nombre': 'Eco-Lujo', 'direccion': 'Miraflores, La Paz', 'lat': -16.5035, 'lng': -68.1195,
    'activo': true, 'servicios': ['Lavado', 'Lavado en seco', 'Planchado'], 'precioKg': 14,
    'precios': {'Terno': 40}, 'entregaDomicilio': true, 'costoEnvio': 10,
  });
  await l.doc('lav3').set({
    'nombre': 'Lavandería Burbujas', 'direccion': 'San Pedro, La Paz', 'lat': -16.5040, 'lng': -68.1365,
    'activo': true, 'servicios': ['Lavado', 'Secado'], 'precioKg': 10, 'entregaDomicilio': false,
  });
  await l.doc('lav4').set({
    'nombre': 'Lava Express Sur', 'direccion': 'Calacoto, La Paz', 'lat': -16.5390, 'lng': -68.0860,
    'activo': true, 'servicios': ['Lavado', 'Planchado'], 'precioKg': 11, 'entregaDomicilio': true,
  });
  await l.doc('lav5').set({
    'nombre': 'Lavandería Cerrada', 'direccion': 'Centro', 'lat': -16.4960, 'lng': -68.1330,
    'activo': false, 'servicios': ['Lavado'],
  });
  for (final (i, e) in [5, 4, 5, 4].indexed) {
    await l.doc('lav1').collection('calificaciones').doc('c$i').set({'estrellas': e});
  }
  return db;
}

void main() {
  setUpAll(cargarFuentesVideo);
  final skip = sinCarpetaVideo;

  testWidgets('s2_landing', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS2);
    await capturarVideo(t, 's2_landing', const LandingScreen(), uid: 'nadie', db: db,
        tam: const Size(390, 2000),
        textos: ['Iniciar sesión / Registrarme', 'LAVANDERÍAS DE LA RED', 'Verificadas y listas',
          'Real Star', 'Eco-Lujo', 'Lavandería Burbujas', 'Lava Express Sur'],
        accion: (t) async {
      final re = find.text('Reintentar');
      if (re.evaluate().isNotEmpty) { await t.tap(re.first); await pumpVarias(t, 8); }
      await t.tap(find.byTooltip('Centrar en mi ubicación').first);
      await pumpVarias(t, 14);
    });
  });
  testWidgets('s2_inicio', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS2);
    await capturarVideo(t, 's2_inicio', const ClientHomeScreen(), uid: 'cli', db: db,
        textos: ['Realizar pedido', 'Lavanderías cerca de ti', 'Ver todas', 'Estás aquí', 'Mi casa',
          'Lavandería (tócala)', 'Pedidos', 'Perfil', 'Mi casa · Cambiar', 'Marcar mi casa', 'tooltip:Centrar en mi ubicación', 'tooltip:Pantalla completa'],
        accion: (t) async {
      final re = find.text('Reintentar');
      if (re.evaluate().isNotEmpty) await t.tap(re.first);
    });
  });
  testWidgets('s2_mapa', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS2);
    await capturarVideo(t, 's2_mapa', const MapaLavanderiasScreen(), uid: 'cli', db: db,
        textos: ['Lavanderías cerca de ti', 'tooltip:Centrar en mi ubicación', 'tooltip:Mi casa',
          'Real Star', 'Eco-Lujo', 'Lavandería Burbujas', 'Lava Express Sur'],
        accion: (t) async {
      final re = find.text('Reintentar');
      if (re.evaluate().isNotEmpty) { await t.tap(re.first); await pumpVarias(t, 8); }
    });
  });
  testWidgets('s2_buscando', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS2);
    await capturarVideo(t, 's2_buscando', const MapaLavanderiasScreen(), uid: 'cli', db: db,
        textos: ['Buscando tu ubicación', 'Lavanderías cerca de ti'], accion: (t) async {
      // Vuelve a pedir la ubicación y captura mientras espera.
      await t.tap(find.byTooltip('Centrar en mi ubicación'));
      await t.pump(const Duration(milliseconds: 1));
    });
  });
  testWidgets('s2_sin_gps', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS2);
    gpsActivoVideo = false;
    await capturarVideo(t, 's2_sin_gps', const MapaLavanderiasScreen(), uid: 'cli', db: db,
        textos: ['Activa el GPS', 'Reintentar', 'tooltip:Mi casa']);
    gpsActivoVideo = true;
  });
  testWidgets('s2_detalle', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS2);
    await capturarVideo(t, 's2_detalle', const MapaLavanderiasScreen(), uid: 'cli', db: db,
        tam: const Size(390, 900),
        textos: ['Real Star', 'Lavado ecológico', 'Atiende', 'km de ti', 'Lavado', 'Planchado',
          'Ofrece recojo', 'Pedir aquí', '4.5', 'Contacto: 72012345'],
        accion: (t) async {
      final re = find.text('Reintentar');
      if (re.evaluate().isNotEmpty) { await t.tap(re.first); await pumpVarias(t, 8); }
      await t.tap(find.byIcon(Icons.location_on).first, warnIfMissed: false);
    });
  });
  testWidgets('s2_realizar', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS2);
    await capturarVideo(t, 's2_realizar', const RealizarPedidoScreen(), uid: 'cli', db: db,
        textos: ['Realizar pedido', 'Usar mi ubicación actual', 'Mi casa', 'Cambiar']);
  });
  testWidgets('s2_realizar_gps', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS2);
    await capturarVideo(t, 's2_realizar_gps', const RealizarPedidoScreen(), uid: 'cli', db: db,
        tam: const Size(390, 1300),
        textos: ['Usar mi ubicación actual', 'Mi casa', 'Real Star', 'Eco-Lujo', 'Lavandería Burbujas',
          'Lava Express Sur', 'Recojo a domicilio', 'Solo en local', 'km'],
        accion: (t) async {
      await t.tap(find.text('Usar mi ubicación actual'));
      await pumpVarias(t, 8);
    });
  });
  testWidgets('s2_realizar_casa', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS2);
    await capturarVideo(t, 's2_realizar_casa', const RealizarPedidoScreen(), uid: 'cli', db: db,
        tam: const Size(390, 1300),
        textos: ['Usar mi ubicación actual', 'Mi casa', 'Cambiar', 'Real Star', 'Eco-Lujo', 'km'],
        accion: (t) async {
      await t.tap(find.text('Mi casa').first);
      await pumpVarias(t, 8);
    });
  });
  testWidgets('s2_marcar_casa', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS2);
    await capturarVideo(t, 's2_marcar_casa', const MarcarCasaScreen(), uid: 'cli', db: db,
        textos: ['Marcar mi casa en el mapa', 'Dirección de tu casa', 'Aquí es mi casa',
          'tooltip:Ir a mi ubicación actual', 'tooltip:Usar la dirección del mapa'],
        accion: (t) async {
      await t.tap(find.byTooltip('Ir a mi ubicación actual'));
      await pumpVarias(t, 14);
    });
  });
}
