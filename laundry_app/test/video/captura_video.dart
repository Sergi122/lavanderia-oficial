// Herramienta para los videos de defensa por módulo: captura una pantalla
// real (Firestore/Auth falsos del banco de mockups) en alta resolución y
// guarda en JSON el rectángulo de cada texto pedido, para resaltarlo.
// VIDEO_DIR=/ruta flutter test test/video/<archivo>_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:laundry_app/core/sesion/auth_repository.dart';
import 'package:laundry_app/core/theme/app_theme.dart';

import '../render/mockups_harness.dart';

export '../render/mockups_harness.dart';

/// Fuentes del banco + la de Jakarta también como fuente por defecto de las
/// pruebas («FlutterTest»), para que los botones sin familia no salgan como
/// barras.
Future<void> cargarFuentesVideo() async {
  await cargarFuentes();
  // google_fonts busca Plus Jakarta (por peso) en la carpeta de soporte de la
  // app; en la prueba esa carpeta es ~/.cache/lav-docs/fuentes/gf.
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => '${Platform.environment['HOME']}/.cache/lav-docs/fuentes/gf');
  final jak = File('${Platform.environment['HOME']}/.cache/lav-docs/fuentes/PlusJakartaSans.ttf');
  final bytes = await jak.readAsBytes();
  for (final n in ['FlutterTest', 'Ahem', 'Arial', 'sans-serif', 'Helvetica', 'Ubuntu', 'Cantarell', 'DejaVu Sans', 'Noto Sans', 'Roboto', '.SF UI Text', 'Segoe UI', 'system-ui', 'Liberation Sans']) {
    final f = FontLoader(n)..addFont(Future.value(ByteData.sublistView(bytes)));
    await f.load();
  }
}

final _home = Platform.environment['HOME'];
final _tiles = '$_home/.cache/lav-docs/videos/tiles';

/// Respuestas simuladas de la red durante la captura: mosaicos reales de
/// OpenStreetMap (de la caché; los que faltan se anotan para bajarlos),
/// backend del código de correo, Nominatim y OSRM.
Future<http.Response> _red(http.Request r) async {
  final u = r.url;
  final m = RegExp(r'/(\d+)/(\d+)/(\d+)\.png$').firstMatch(u.path);
  if (m != null) {
    final f = File('$_tiles/${m[1]}/${m[2]}/${m[3]}.png');
    if (Platform.environment['VIDEO_DEBUG'] != null) {
      // ignore: avoid_print
      print('tile ${m[1]}/${m[2]}/${m[3]} ${f.existsSync()}');
    }
    if (f.existsSync()) {
      return http.Response.bytes(f.readAsBytesSync(), 200,
          headers: {'content-type': 'image/png'});
    }
    File('$_tiles/faltan.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync('${m[1]}/${m[2]}/${m[3]}\n', mode: FileMode.append);
    return http.Response('', 404);
  }
  final extra = respuestasExtra[u.path];
  if (extra != null) return http.Response.bytes(utf8.encode(extra.$2), extra.$1,
      headers: {'content-type': 'application/json; charset=utf-8'});
  if (u.path.endsWith('/codigo/enviar')) return http.Response('{"ok":true}', 200);
  if (u.path.endsWith('/codigo/verificar')) {
    return http.Response('{"error":"incorrecto","restantes":4}', 400);
  }
  if (u.host.contains('nominatim')) {
    return http.Response.bytes(utf8.encode(jsonEncode({
      'display_name': 'Avenida 20 de Octubre, Sopocachi, La Paz, Bolivia',
      'address': {'road': 'Avenida 20 de Octubre', 'suburb': 'Sopocachi', 'city': 'La Paz'},
    })), 200, headers: {'content-type': 'application/json; charset=utf-8'});
  }
  return http.Response('', 404);
}

/// Respuestas por ruta (path → (código, cuerpo)) que una prueba puede poner.
final respuestasExtra = <String, (int, String)>{};

/// GPS simulado (Sopocachi) para que las pantallas con mapa no muestren el
/// error del plugin.
/// false = GPS apagado (para mostrar el aviso de «Reintentar»).
bool gpsActivoVideo = true;

void simularGps({double lat = -16.5095, double lng = -68.1265}) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('flutter.baseflow.com/geolocator'),
          (call) async {
    switch (call.method) {
      case 'isLocationServiceEnabled':
        return gpsActivoVideo;
      case 'checkPermission':
      case 'requestPermission':
        return 3;
      case 'getCurrentPosition':
      case 'getLastKnownPosition':
        return {
          'latitude': lat, 'longitude': lng, 'timestamp': DateTime.now().millisecondsSinceEpoch,
          'accuracy': 8.0, 'altitude': 3600.0, 'altitude_accuracy': 1.0, 'heading': 0.0,
          'heading_accuracy': 1.0, 'speed': 0.0, 'speed_accuracy': 0.0, 'is_mocked': false,
        };
    }
    return null;
  });
}

final sinCarpetaVideo = Platform.environment['VIDEO_DIR'] == null;

Future<void> pumpVarias(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 90)));
    await t.pump(const Duration(milliseconds: 250));
  }
}

Future<void> capturarVideo(
  WidgetTester tester,
  String nombre,
  Widget pantalla, {
  required String uid,
  Size tam = tamMovil,
  List<String> textos = const [],
  MockFirebaseAuth? auth,
  FakeFirebaseFirestore? db,
  List<Override> extra = const [],
  Future<void> Function(WidgetTester)? accion,
}) =>
    http.runWithClient(
      () => _capturar(tester, nombre, pantalla, uid: uid, tam: tam, textos: textos,
          auth: auth, db: db, extra: extra, accion: accion),
      () => MockClient(_red),
    );

Future<void> _capturar(
  WidgetTester tester,
  String nombre,
  Widget pantalla, {
  required String uid,
  required Size tam,
  required List<String> textos,
  MockFirebaseAuth? auth,
  FakeFirebaseFirestore? db,
  required List<Override> extra,
  Future<void> Function(WidgetTester)? accion,
}) async {
  simularGps();
  final firestore = db ?? await tester.runAsync(sembrar);
  final a = auth ??
      MockFirebaseAuth(
        signedIn: uid != 'nadie',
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
  // Sombras reales (en las pruebas salen como un aro negro).
  debugDisableShadows = false;
  await tester.pumpWidget(ProviderScope(
    overrides: [
      firebaseAuthProvider.overrideWithValue(a),
      firestoreProvider.overrideWithValue(firestore!),
      ...extra,
    ],
    child: RepaintBoundary(
      key: key,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: _conJakarta(tema),
        routerConfig: router,
      ),
    ),
  ));
  await pumpVarias(tester, 8);
  if (accion != null) {
    await accion(tester);
    await pumpVarias(tester, 4);
  }
  // Textos sin familia (estilos locales de botones) salen como barras en las
  // pruebas: les ponemos Jakarta directamente en el RenderParagraph.
  for (final r in tester.allRenderObjects.whereType<RenderParagraph>()) {
    final t = r.text;
    if (t is TextSpan && t.style?.fontFamily == 'Jakarta' && t.text == null) continue;
    r.text = TextSpan(style: const TextStyle(fontFamily: 'Jakarta'), children: [t]);
  }
  await tester.pump();
  final rects = <String, List<double>>{};
  final datosExtra = <String, dynamic>{};
  for (final t in textos) {
    if (t.startsWith('tipo:')) {
      final nombreTipo = t.substring(5);
      final f = find.byWidgetPredicate((w) => w.runtimeType.toString() == nombreTipo);
      if (f.evaluate().isEmpty) continue;
      final r = tester.getRect(f.first);
      rects[t] = [r.left, r.top, r.width, r.height];
      final w = f.evaluate().first.widget as dynamic;
      try {
        datosExtra[t] = jsonDecode(jsonEncode(w.datos, toEncodable: (o) => o.toString()));
      } catch (_) {}
      continue;
    }
    final f = t.startsWith('tooltip:')
        ? find.byTooltip(t.substring(8))
        : t.startsWith('icono:')
            ? find.byIcon(IconData(int.parse(t.substring(6)), fontFamily: 'MaterialIcons'))
            : find.textContaining(t, findRichText: true);
    if (f.evaluate().isEmpty) continue;
    final r = tester.getRect(f.first);
    rects[t] = [r.left, r.top, r.width, r.height];
  }
  // Cada mapa: rectángulo + cámara (centro y zoom) para rellenar después los
  // mosaicos que en la prueba no alcanzan a pintarse.
  final mapas = <List<double>>[];
  for (final el in find.byType(TileLayer).evaluate()) {
    final cam = MapCamera.maybeOf(el);
    final ro = el.findRenderObject();
    if (cam == null || ro is! RenderBox || !ro.hasSize) continue;
    final o = ro.localToGlobal(Offset.zero);
    mapas.add([o.dx, o.dy, ro.size.width, ro.size.height,
        cam.center.latitude, cam.center.longitude, cam.zoom]);
  }
  if (mapas.isNotEmpty) rects['@mapa'] = mapas.first.sublist(0, 4);
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2.5);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(Platform.environment['VIDEO_DIR'] ?? '/tmp')
      ..createSync(recursive: true);
    File('${dir.path}/$nombre.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    File('${dir.path}/$nombre.json').writeAsStringSync(jsonEncode({
      'escala': 2.5,
      'tam': [tam.width, tam.height],
      'rects': rects,
      'mapas': mapas,
      'datos': datosExtra,
      'faltan': textos.where((t) => !rects.containsKey(t)).toList(),
    }));
  });
  tester.takeException();
  debugDisableShadows = true;
}

/// Los botones del tema traen su propio TextStyle sin familia: se la ponemos.
ThemeData _conJakarta(ThemeData t) {
  ButtonStyle? fam(ButtonStyle? st) {
    final base = st?.textStyle?.resolve({}) ?? const TextStyle();
    return (st ?? const ButtonStyle()).copyWith(
      textStyle: WidgetStatePropertyAll(base.copyWith(fontFamily: 'Jakarta')),
    );
  }
  return t.copyWith(
    textTheme: t.textTheme.apply(fontFamily: 'Jakarta'),
    primaryTextTheme: t.primaryTextTheme.apply(fontFamily: 'Jakarta'),
    filledButtonTheme: FilledButtonThemeData(style: fam(t.filledButtonTheme.style)),
    elevatedButtonTheme: ElevatedButtonThemeData(style: fam(t.elevatedButtonTheme.style)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: fam(t.outlinedButtonTheme.style)),
    textButtonTheme: TextButtonThemeData(style: fam(t.textButtonTheme.style)),
  );
}
