// Capturas del video de defensa del Sprint 8 · Afiliación de lavanderías y repartidores.
// VIDEO_DIR=/ruta flutter test test/video/s8_afiliacion_video_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/core/verificacion/paso_identidad.dart';
import 'package:laundry_app/core/widgets/revision_solicitudes.dart';
import 'package:laundry_app/modulos/afiliacion/pantallas/abrir_lavanderia_screen.dart';
import 'package:laundry_app/modulos/afiliacion/pantallas/postular_repartidor_screen.dart';

import 'captura_video.dart';

final _img = jsonDecode(File('${Platform.environment['HOME']}/.cache/lav-docs/videos/s8_imgs.json').readAsStringSync())
    as Map<String, dynamic>;

VerificacionIdentidad _ident() => VerificacionIdentidad(
      nombre: 'Andrea Lima Torrez', ci: '7012345', telefono: '71234567',
      carnetAnverso: base64Decode(_img['ca']), carnetReverso: base64Decode(_img['cr']),
      selfieFrente: base64Decode(_img['sf']), selfieLado: base64Decode(_img['si']));

Future<dynamic> sembrarS8() async {
  final db = await sembrar();
  final t = Timestamp.fromDate(DateTime.now().subtract(const Duration(hours: 2)));
  await db.collection('solicitudes_lavanderia').doc('solA').set({
    'propietarioUid': 'solA', 'nombre': 'Lavandería Burbujas', 'nit': '1234567019', 'direccion': 'Calle 21 de Calacoto',
    'lat': -16.5410, 'lng': -68.0835, 'servicios': ['Lavado', 'Planchado', 'Secado'],
    'precios': {'Lavado': 10, 'Planchado': 6}, 'precioKg': 11, 'mostrarPrecios': true,
    'entregaDomicilio': true, 'costoEnvio': 8, 'estado': 'pendiente', 'creadoEn': t,
    'nombrePropietario': 'Andrea Lima Torrez', 'ciPropietario': '7012345', 'telefonoPropietario': '71234567',
    'verificacionAutomaticaDistancia': 0.38, 'verificacionAutomaticaCoincide': true, 'pruebaVidaOk': true,
    'fotosBase64': [_img['l1'], _img['l2'], _img['l3']],
    'carnetAnversoBase64': _img['ca'], 'carnetReversoBase64': _img['cr'],
    'selfieFrenteBase64': _img['sf'], 'selfieIzquierdaBase64': _img['si'], 'selfieDerechaBase64': _img['sd'],
  });
  await db.collection('solicitudes_repartidor').doc('solR').set({
    'uid': 'solR', 'nombre': 'Kevin Mamani', 'ci': '8123456', 'telefono': '73456789', 'placaMoto': '4521-KPT',
    'estado': 'pendiente', 'creadoEn': t, 'verificacionAutomaticaDistancia': 0.61,
    'verificacionAutomaticaCoincide': false, 'pruebaVidaOk': true,
    'posibleDuplicado': true, 'motivoDuplicado': 'Otra persona con CI distinto ya registró la misma placa de moto (4521-KPT) — posible suplantación.',
    'carnetAnversoBase64': _img['ca'], 'carnetReversoBase64': _img['cr'], 'matriculaMotoBase64': _img['mat'],
    'licenciaConducirBase64': _img['lic'], 'selfieFrenteBase64': _img['sf'], 'selfieIzquierdaBase64': _img['si'],
    'selfieDerechaBase64': _img['sd'],
  });
  return db;
}

Widget _pantalla(Widget w) => Scaffold(body: w);

void main() {
  setUpAll(cargarFuentesVideo);
  final skip = sinCarpetaVideo;

  testWidgets('s8_identidad', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS8);
    await capturarVideo(t, 's8_identidad', const AbrirLavanderiaScreen(), uid: 'cli', db: db, tam: const Size(390, 1000),
        textos: ['Verifica tu identidad', 'Nombre completo', 'Carnet de identidad', 'Anverso', 'Reverso',
          'Selfie de verificación', 'Enviar verificación']);
  });
  testWidgets('s8_abrir', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS8);
    await capturarVideo(t, 's8_abrir', AbrirLavanderiaScreen(identidadInicial: _ident()), uid: 'cli', db: db,
        tam: const Size(390, 2300),
        textos: ['Abrir mi lavandería', 'Lavandería Eco-Lujo', 'Ubicación del local', 'Dirección del local',
          '¿Qué servicios ofreces?', 'Mostrar precios a los clientes', 'Precio por kg', 'Ofrezco recojo a domicilio',
          'Fotos del local (hasta 3)', 'Enviar solicitud', 'tooltip:Usar mi ubicación', 'Lavado en seco', 'Declaro',
          'Nombre de la lavandería', 'NIT (opcional)']);
  });
  testWidgets('s8_abrir_incompleta', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS8);
    await capturarVideo(t, 's8_abrir_incompleta', AbrirLavanderiaScreen(identidadInicial: _ident()), uid: 'cli', db: db,
        tam: const Size(390, 2300), textos: ['Elige al menos un servicio', 'Marca la ubicación', 'Enviar solicitud', 'Declaro'],
        accion: (t) async {
      await t.enterText(find.byType(TextField).first, 'Lavandería Burbujas');
      await t.enterText(find.byType(TextField).at(2), 'Calle 21 de Calacoto');
      await pumpVarias(t, 2);
      final cb = find.byType(Checkbox);
      await t.ensureVisible(cb.last); await pumpVarias(t, 2);
      await t.tap(cb.last); await pumpVarias(t, 2);
      final b = find.text('Enviar solicitud');
      await t.ensureVisible(b); await pumpVarias(t, 2);
      await t.tap(b); await t.pump(const Duration(milliseconds: 300));
    });
  });
  testWidgets('s8_repartidor', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS8);
    await capturarVideo(t, 's8_repartidor', PostularRepartidorScreen(identidadInicial: _ident()), uid: 'cli', db: db,
        tam: const Size(390, 1000),
        textos: ['Repartir pedidos', 'Placa de la moto', 'matrícula', 'licencia', 'Enviar solicitud']);
  });
  testWidgets('s8_repartidor_falta', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS8);
    await capturarVideo(t, 's8_repartidor_falta', PostularRepartidorScreen(identidadInicial: _ident()), uid: 'cli', db: db,
        tam: const Size(390, 1000), textos: ['Sube una foto de la matrícula', 'Enviar solicitud'], accion: (t) async {
      await t.enterText(find.byType(TextField).first, '4521-KPT');
      final b = find.text('Enviar solicitud');
      await t.ensureVisible(b); await pumpVarias(t, 2);
      await t.tap(b); await t.pump(const Duration(milliseconds: 300));
    });
  });
  testWidgets('s8_revision_local', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS8);
    await capturarVideo(t, 's8_revision_local', _pantalla(const ListaSolicitudesLavanderia()), uid: 'sa', db: db,
        tam: const Size(900, 2200),
        textos: ['Lavandería Burbujas', 'Andrea', 'Carnet', 'Selfies', 'coincide', 'Coincide', 'Fotos del local',
          'Ver ubicación en Google Maps', 'Rechazar', 'Aprobar local', 'NIT', 'Lavado'],
        accion: (t) async { await pumpVarias(t, 10); });
  });
  testWidgets('s8_revision_repartidor', skip: skip, (t) async {
    final db = await t.runAsync(sembrarS8);
    await capturarVideo(t, 's8_revision_repartidor', _pantalla(const ListaSolicitudesRepartidor()), uid: 'sa', db: db,
        tam: const Size(900, 2200),
        textos: ['Kevin Mamani', '4521-KPT', 'duplicado', 'Duplicado', 'Carnet', 'Selfies', 'Matrícula', 'Licencia',
          'revisión manual', 'Rechazar', 'Aprobar', 'Comparación automática', 'Otra persona'],
        accion: (t) async { await pumpVarias(t, 10); });
  });
}
