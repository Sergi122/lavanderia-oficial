// Banco de capturas para comparar las pantallas reales con los mockups de
// Figma (WF-01…WF-18). Firestore y Auth falsos con datos de ejemplo; nada
// toca Firebase real. Las capturas van a $SHOTS_DIR (o /tmp).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:laundry_app/core/sesion/auth_repository.dart';
import 'package:laundry_app/core/theme/app_theme.dart';

const tamMovil = Size(390, 844);
const tamWeb = Size(1280, 820);

Future<void> cargarFuentes() async {
  GoogleFonts.config.allowRuntimeFetching = false;
  const dir = '/opt/flutter/bin/cache/artifacts/material_fonts';
  final iconos = FontLoader('MaterialIcons')
    ..addFont(File('$dir/MaterialIcons-Regular.otf')
        .readAsBytes()
        .then((b) => ByteData.sublistView(b)));
  await iconos.load();
  final jak = File('${Platform.environment['HOME']}/.cache/lav-docs/fuentes/PlusJakartaSans.ttf');
  if (jak.existsSync()) {
    final bytes = await jak.readAsBytes();
    for (final nombre in [
      'Jakarta',
      'PlusJakartaSans_regular',
      'PlusJakartaSans_500',
      'PlusJakartaSans_600',
      'PlusJakartaSans_700',
      'PlusJakartaSans_800',
      'Roboto',
    ]) {
      final f = FontLoader(nombre)..addFont(Future.value(ByteData.sublistView(bytes)));
      await f.load();
    }
  }
}

Timestamp hace(Duration d) => Timestamp.fromDate(DateTime.now().subtract(d));

/// Datos de ejemplo parecidos a los del mockup.
Future<FakeFirebaseFirestore> sembrar() async {
  final db = FakeFirebaseFirestore();
  final u = db.collection('usuarios');
  await u.doc('cli').set({
    'nombre': 'Ana Quispe', 'nombres': 'Ana', 'apellidos': 'Quispe',
    'email': 'ana@correo.com', 'role': 'cliente', 'direccion': 'Sopocachi, La Paz',
    'ubicacionLat': -16.51, 'ubicacionLng': -68.13,
  });
  await u.doc('emp').set({
    'nombre': 'Juan Choque', 'email': 'juan@correo.com', 'role': 'empleado',
    'lavanderiaId': 'lav1', 'actividad': 'lavando',
  });
  await u.doc('rep').set({
    'nombre': 'Diego Mamani', 'email': 'diego@correo.com', 'role': 'repartidor',
    'disponibleEncargos': true,
  });
  await u.doc('adm').set({
    'nombre': 'Rosa Salazar', 'email': 'rosa@correo.com', 'role': 'admin',
    'lavanderiaId': 'lav1',
  });
  await u.doc('sa').set({
    'nombre': 'Superadmin', 'email': 'sa@correo.com', 'role': 'superadmin',
  });
  await db.collection('lavanderias').doc('lav1').set({
    'nombre': 'Real Star', 'direccion': 'Sopocachi, La Paz',
    'descripcion': 'Lavado ecológico y planchado a vapor en Sopocachi.',
    'lat': -16.512, 'lng': -68.128, 'activo': true, 'propietarioUid': 'adm',
    'servicios': ['Lavado', 'Planchado'], 'precioKg': 12,
    'precios': {'Terno': 35, 'Vestido': 50, 'Edredón': 40},
    'entregaDomicilio': true, 'costoEnvio': 8, 'costoKmExtra': 2,
    'descuentoPorDocena': 10, 'descuentoMaximoPorcentaje': 25,
  });
  await db.collection('convocatorias').doc('conv1').set({
    'lavanderiaId': 'lav1', 'lavanderiaNombre': 'Lavandería Real Star · Sopocachi',
    'puesto': 'Empleado de lavado', 'salario': 2500, 'horario': 'Lun–Sáb 8–17',
    'descripcion': 'Manejo de lavadoras industriales, clasificación de prendas y atención al cliente.',
    'abierta': true, 'creadoEn': hace(const Duration(hours: 3)),
  });
  final p = db.collection('pedidos');
  Map<String, dynamic> ped(String cli, String nombre, String estado,
          {String entrega = 'recojoDomicilio', int h = 2, String? rep}) =>
      {
        'clienteId': cli, 'clienteNombre': nombre,
        'lavanderiaId': 'lav1', 'lavanderiaNombre': 'Real Star',
        'prendas': {'Camisas / blusas': 3, 'Pantalones': 2, 'Chompas': 1},
        'estado': estado, 'tipoEntrega': entrega,
        'costoPrendas': 118.6, 'costoEnvio': entrega == 'recojoDomicilio' ? 8 : 0,
        'creadoEn': hace(Duration(hours: h)),
        'direccionRecojo': 'Av. 20 de Octubre #123',
        'recojoLat': -16.509, 'recojoLng': -68.126,
        'repartidorUid': ?rep,
        if (rep != null) 'repartidorNombre': 'Diego Mamani',
      };
  await p.doc('P0142').set(ped('cli', 'Ana Quispe', 'enProceso', rep: 'rep'));
  await p.doc('P0143').set(ped('c2', 'Luis Mamani', 'recibido', entrega: 'clienteLleva', h: 1));
  await p.doc('P0139').set(ped('c3', 'Rosa Choque', 'listo', h: 5));
  await p.doc('P0146').set(ped('c4', 'Carla Vargas', 'recibido', h: 0));
  return db;
}

Future<void> capturar(
  WidgetTester tester,
  String nombre,
  Widget pantalla, {
  required String uid,
  Size tam = tamMovil,
  List<Override> extra = const [],
  FakeFirebaseFirestore? db,
  Future<void> Function(WidgetTester)? accion,
}) async {
  final firestore = db ?? await tester.runAsync(sembrar);
  final auth = MockFirebaseAuth(
    signedIn: true,
    mockUser: MockUser(uid: uid, email: '$uid@correo.com', isEmailVerified: true),
  );
  final key = GlobalKey();
  await tester.binding.setSurfaceSize(tam);
  tester.view.physicalSize = tam;
  tester.view.devicePixelRatio = 1;
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => pantalla),
    GoRoute(path: '/:a', builder: (_, _) => const SizedBox()),
    GoRoute(path: '/:a/:b', builder: (_, _) => const SizedBox()),
    GoRoute(path: '/:a/:b/:c', builder: (_, _) => const SizedBox()),
  ]);
  final tema = AppTheme.light();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      firebaseAuthProvider.overrideWithValue(auth),
      firestoreProvider.overrideWithValue(firestore!),
      ...extra,
    ],
    child: RepaintBoundary(
      key: key,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: tema.copyWith(
          textTheme: tema.textTheme.apply(fontFamily: 'Jakarta'),
        ),
        routerConfig: router,
      ),
    ),
  ));
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 250));
  }
  if (accion != null) {
    await accion(tester);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(Platform.environment['SHOTS_DIR'] ?? '/tmp')
      ..createSync(recursive: true);
    File('${dir.path}/$nombre.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
  // Errores de red de mapas/fuentes no cuentan; los de layout sí.
  final e = tester.takeException();
  if (e != null && '$e'.contains('overflowed')) {
    // ignore: avoid_print
    print('[$nombre] OVERFLOW: $e');
  }
}
