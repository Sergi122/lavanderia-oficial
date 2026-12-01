// Prueba de punta a punta (E2E), caso CP-6.7 del documento: el cliente inicia
// sesión y crea un pedido, usando las PANTALLAS REALES de la app y tocando
// botones como lo haría una persona.
//
// El backend es simulado en memoria (Firebase Auth + Firestore falsos), así la
// prueba se puede repetir mil veces sin ensuciar la base real ni necesitar
// contraseñas reales.
//
// Correr sin abrir ninguna ventana (headless):
//   flutter test test/e2e/login_y_pedido_e2e_test.dart
// En un celular real o emulador (misma prueba):
//   flutter test integration_test/login_y_pedido_e2e_test.dart -d <id-celular>
import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:laundry_app/core/contrato/modelos/lavanderia.dart';
import 'package:laundry_app/core/sesion/auth_repository.dart';
import 'package:laundry_app/modulos/cuentas/pantallas/login_screen.dart';
import 'package:laundry_app/modulos/pedidos_cliente/pantallas/nuevo_pedido_screen.dart';

const _correo = 'cliente.e2e@lavanderia.test';
const _clave = 'ClaveE2E-123';

class _AuthFalso extends MockFirebaseAuth {
  _AuthFalso()
    : super(
        mockUser: MockUser(uid: 'cli-e2e', email: _correo, isEmailVerified: true),
      );

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) {
    if (email != _correo || password != _clave) {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    return super.signInWithEmailAndPassword(email: email, password: password);
  }
}

/// Avisa a go_router cuando cambia la sesión (igual que la app real).
class _Refresco extends ChangeNotifier {
  _Refresco(Stream<User?> s) {
    _sub = s.listen((_) => notifyListeners());
  }
  late final StreamSubscription<User?> _sub;
  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

Future<void> _esperar(WidgetTester t, [int veces = 6]) async {
  for (var i = 0; i < veces; i++) {
    await t.pump(const Duration(milliseconds: 150));
  }
}

void main() {
  testWidgets('CP-6.7 E2E: login correcto → nuevo pedido de 2 jeans → queda guardado',
      (tester) async {
    // Pantalla de celular (1080x2400): sin esto el área de prueba es 800x600.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final auth = _AuthFalso();
    final db = FakeFirebaseFirestore();
    final lavanderia = Lavanderia.fromMap('L1', {
      'nombre': 'Lavandería E2E',
      'precios': {'Jeans': 10.0, 'Camisas / blusas': 6.0},
      'costoEnvio': 8,
      'entregaDomicilio': true,
      'activo': true,
    });
    await db.collection('lavanderias').doc('L1').set({'nombre': 'Lavandería E2E'});
    await db.collection('usuarios').doc('cli-e2e').set({
      'nombre': 'Cliente E2E',
      'email': _correo,
      'role': 'cliente',
    });

    final refresco = _Refresco(auth.authStateChanges());
    addTearDown(refresco.dispose);
    final router = GoRouter(
      initialLocation: '/login',
      refreshListenable: refresco,
      redirect: (_, s) => auth.currentUser != null && s.matchedLocation == '/login'
          ? '/cliente/nuevo'
          : null,
      routes: [
        GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
        GoRoute(
          path: '/cliente/nuevo',
          builder: (_, _) => NuevoPedidoScreen(lavanderia: lavanderia),
        ),
        GoRoute(
          path: '/cliente',
          builder: (_, _) => const Scaffold(body: Text('INICIO CLIENTE')),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(auth),
          firestoreProvider.overrideWithValue(db),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await _esperar(tester);

    // 1) Login
    await tester.enterText(
        find.byKey(const Key('campo-correo')), _correo);
    await tester.enterText(
        find.byKey(const Key('campo-clave')), _clave);
    await tester.ensureVisible(find.text('Iniciar sesión'));
    await tester.tap(find.text('Iniciar sesión'));
    await _esperar(tester, 10);
    expect(find.byType(NuevoPedidoScreen), findsOneWidget,
        reason: 'tras el login debe abrir la pantalla de pedido');

    // 2) Agregar 2 jeans (botón "+" de la fila Jeans)
    final filaJeans = find
        .ancestor(of: find.text('Jeans'), matching: find.byType(Row))
        .first;
    final mas = find.descendant(
      of: filaJeans,
      matching: find.byIcon(Icons.add_rounded),
    );
    await tester.ensureVisible(mas);
    await tester.tap(mas);
    await tester.pump();
    await tester.tap(mas);
    await _esperar(tester, 2);

    // 3) Confirmar
    final confirmar = find.text('Confirmar pedido');
    await tester.ensureVisible(confirmar);
    await tester.tap(confirmar);
    await _esperar(tester, 10);

    // 4) Verificar: volvió al inicio y el pedido quedó en la base
    expect(find.text('INICIO CLIENTE'), findsOneWidget);
    final pedidos = await db.collection('pedidos').get();
    expect(pedidos.docs, hasLength(1));
    final p = pedidos.docs.single.data();
    expect(p['clienteId'], 'cli-e2e');
    expect(p['lavanderiaId'], 'L1');
    expect(p['estado'], 'recibido');
    expect(p['prendas'], {'Jeans': 2});
    expect(p['costoPrendas'], 20);
  });
}
