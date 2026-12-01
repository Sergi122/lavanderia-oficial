// El cliente cierra sesión desde «Perfil» (la cabecera del inicio ya no tiene
// el botón de salir desde el rediseño del 19-nov).
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:laundry_app/core/sesion/auth_repository.dart';
import 'package:laundry_app/modulos/cuentas/pantallas/perfil_screen.dart';

void main() {
  testWidgets('el cliente puede cerrar sesión desde Perfil', (tester) async {
    final db = FakeFirebaseFirestore();
    await db.collection('usuarios').doc('cli').set({
      'nombre': 'Ana Quispe',
      'email': 'ana@correo.com',
      'role': 'cliente',
    });
    final auth = MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(uid: 'cli', email: 'ana@correo.com'),
    );
    await tester.binding.setSurfaceSize(const Size(400, 900));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(auth),
          firestoreProvider.overrideWithValue(db),
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            routes: [
              GoRoute(path: '/', builder: (_, _) => const PerfilScreen()),
              GoRoute(path: '/:a', builder: (_, _) => const SizedBox()),
              GoRoute(path: '/:a/:b', builder: (_, _) => const SizedBox()),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final boton = find.byKey(const Key('cerrar-sesion'));
    await tester.scrollUntilVisible(boton, 300);
    expect(find.text('Cerrar sesión'), findsOneWidget);
    await tester.tap(boton);
    await tester.pump(const Duration(milliseconds: 300));

    expect(auth.currentUser, isNull);
  });
}
