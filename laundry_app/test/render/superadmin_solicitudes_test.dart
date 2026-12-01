import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/core/contrato/datos/afiliacion_repository.dart';
import 'package:laundry_app/core/contrato/modelos/app_user.dart';
import 'package:laundry_app/core/contrato/modelos/solicitud_lavanderia.dart';
import 'package:laundry_app/core/contrato/modelos/solicitud_repartidor.dart';
import 'package:laundry_app/modulos/plataforma/datos/superadmin_repository.dart';
import 'package:laundry_app/modulos/plataforma/pantallas/superadmin_home_screen.dart';

// El superadministrador revisa en su panel, en una sola etapa, los locales
// por aprobar y las postulaciones de repartidor (datos de ejemplo).
Future<void> _cargarFuentes() async {
  const dir = '/opt/flutter/bin/cache/artifacts/material_fonts';
  if (!File('$dir/Roboto-Regular.ttf').existsSync()) return;
  final roboto = FontLoader('Roboto');
  for (final f in ['Regular', 'Medium', 'Bold']) {
    roboto.addFont(
      File('$dir/Roboto-$f.ttf').readAsBytes().then((b) => ByteData.sublistView(b)),
    );
  }
  await roboto.load();
  final iconos = FontLoader('MaterialIcons')
    ..addFont(
      File('$dir/MaterialIcons-Regular.otf')
          .readAsBytes()
          .then((b) => ByteData.sublistView(b)),
    );
  await iconos.load();
}

void main() {
  testWidgets('panel del superadmin: solicitudes de afiliación', (tester) async {
    await tester.runAsync(_cargarFuentes);
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(1000, 1250));
    final local = SolicitudLavanderia.fromMap({
      'propietarioUid': 'u1',
      'nombrePropietario': 'Dueña de ejemplo',
      'ciPropietario': '1234567',
      'telefonoPropietario': '70000000',
      'nombre': 'Lavandería de ejemplo',
      'nit': '1020304050',
      'direccion': 'Av. de ejemplo 123, La Paz',
      'lat': -16.5,
      'lng': -68.15,
      'servicios': ['Lavado', 'Planchado'],
      'estado': 'pendiente',
      'verificacionAutomaticaDistancia': 0.41,
      'verificacionAutomaticaCoincide': true,
    });
    final repartidor = SolicitudRepartidor.fromMap({
      'uid': 'u2',
      'nombre': 'Repartidor de ejemplo',
      'telefono': '71111111',
      'ci': '7654321',
      'placaMoto': '1234-ABC',
      'estado': 'pendiente',
      'verificacionAutomaticaDistancia': 0.38,
      'verificacionAutomaticaCoincide': true,
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usuariosConAltaProvider.overrideWith(
            (ref) => Stream.value(<ConAlta<AppUser>>[]),
          ),
          solicitudesLavanderiaPendientesProvider.overrideWith(
            (ref) => Stream.value([local]),
          ),
          solicitudesRepartidorPendientesProvider.overrideWith(
            (ref) => Stream.value([repartidor]),
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Roboto'),
          home: RepaintBoundary(key: key, child: const SuperadminHomeScreen()),
        ),
      ),
    );
    Future<void> foto(String nombre) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      await tester.runAsync(() async {
        final b =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 1.2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory(Platform.environment['SHOTS_DIR'] ?? '/tmp')
          ..createSync(recursive: true);
        File('${dir.path}/$nombre.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    await tester.tap(find.text('Lavanderías por aprobar').first);
    await foto('superadmin_locales_por_aprobar');
    expect(find.text('Lavandería de ejemplo'), findsOneWidget);
    expect(find.text('Carnet del propietario'), findsOneWidget);
    expect(find.text('Aprobar local'), findsOneWidget);

    await tester.tap(find.text('Repartidores por aprobar').first);
    await foto('superadmin_repartidores_por_aprobar');
    expect(find.text('Repartidor de ejemplo'), findsOneWidget);
    expect(find.text('Aprobar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
