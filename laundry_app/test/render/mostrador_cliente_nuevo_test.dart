import 'dart:io';
import 'dart:ui' as ui;

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/core/contrato/datos/lavanderia_repository.dart';
import 'package:laundry_app/core/contrato/modelos/app_user.dart';
import 'package:laundry_app/core/sesion/auth_repository.dart';
import 'package:laundry_app/modulos/procesamiento/datos/pedido_presencial_repository.dart';
import 'package:laundry_app/modulos/procesamiento/pantallas/pedido_presencial_screen.dart';

// HU-20: el cliente no tiene la app; el empleado lo registra en el mostrador.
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
  testWidgets('mostrador: registrar cliente que no tiene la app', (tester) async {
    await tester.runAsync(_cargarFuentes);
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(480, 1100));
    final db = FakeFirebaseFirestore();
    final repo = PedidoPresencialRepository(
      db,
      MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'emp1')),
    );
    const yo = AppUser(
      uid: 'emp1',
      nombre: 'Ana',
      email: 'ana@x.com',
      role: UserRole.empleado,
      lavanderiaId: 'lav1',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentAppUserProvider.overrideWith((ref) => Stream.value(yo)),
          pedidoPresencialRepositoryProvider.overrideWithValue(repo),
          lavanderiaPorIdProvider.overrideWith((ref, id) => Stream.value(null)),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Roboto'),
          home: RepaintBoundary(key: key, child: const PedidoPresencialScreen()),
        ),
      ),
    );
    Future<void> foto(String nombre) async {
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.runAsync(() async {
        final b =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 1.5);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory(Platform.environment['SHOTS_DIR'] ?? '/tmp')
          ..createSync(recursive: true);
        File('${dir.path}/$nombre.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    await tester.pump();
    await tester.enterText(find.byKey(const Key('presencial-buscar')), '9988776 LP');
    await tester.tap(find.text('Buscar'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(find.text('No se encontró'), findsOneWidget);
    await tester.tap(find.byKey(const Key('presencial-registrar-nuevo')));
    await tester.pump();
    // el carnet buscado ya viene escrito
    expect(
      tester.widget<TextField>(find.byKey(const Key('presencial-nuevo-ci'))).controller!.text,
      '9988776 LP',
    );
    await tester.enterText(find.byKey(const Key('presencial-nuevo-nombre')), 'Juana Quispe');
    await tester.enterText(find.byKey(const Key('presencial-nuevo-tel')), '71234567');
    await foto('mostrador_cliente_nuevo_form');

    await tester.tap(find.byKey(const Key('presencial-nuevo-guardar')));
    await tester.pump();
    await foto('mostrador_cliente_nuevo_listo');
    expect(find.text('Cliente nuevo'), findsOneWidget);
    expect(find.text('Juana Quispe'), findsOneWidget);
    expect(find.textContaining('sin la app'), findsOneWidget);
    expect(find.byKey(const Key('presencial-crear')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mostrador: datos incompletos muestran error', (tester) async {
    await tester.binding.setSurfaceSize(const Size(480, 1100));
    final repo = PedidoPresencialRepository(
      FakeFirebaseFirestore(),
      MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'emp1')),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentAppUserProvider.overrideWith(
            (ref) => Stream.value(const AppUser(
              uid: 'emp1', nombre: 'Ana', email: 'a@x.com',
              role: UserRole.empleado, lavanderiaId: 'lav1',
            )),
          ),
          pedidoPresencialRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: PedidoPresencialScreen()),
      ),
    );
    await tester.pump();
    await tester.enterText(find.byKey(const Key('presencial-buscar')), 'nadie@x.com');
    await tester.tap(find.text('Buscar'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await tester.tap(find.byKey(const Key('presencial-registrar-nuevo')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('presencial-nuevo-guardar')));
    await tester.pump();
    expect(find.textContaining('nombre y apellido'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('presencial-nuevo-nombre')), 'Juana Quispe');
    await tester.enterText(find.byKey(const Key('presencial-nuevo-ci')), '12');
    await tester.tap(find.byKey(const Key('presencial-nuevo-guardar')));
    await tester.pump();
    expect(find.textContaining('Revisa el carnet'), findsOneWidget);
    expect(find.text('Cliente nuevo'), findsNothing);
  });
}
