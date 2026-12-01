// Casos CP-1.1 a CP-1.6 (Sprint 1, sección «Pruebas del Sprint» del documento): inicio de sesión.
//
// Pruebas de la pantalla de login AISLADAS: Firebase Auth y Firestore son
// simulados (firebase_auth_mocks + fake_cloud_firestore), así que no se toca
// ningún proyecto real ni hace falta internet.
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/core/sesion/auth_repository.dart';
import 'package:laundry_app/modulos/cuentas/pantallas/login_screen.dart';

const _correo = 'cliente.prueba@lavanderia.test';
const _clave = 'Test1234';

/// Firebase Auth simulado que, como el real, solo acepta la contraseña
/// registrada; con otra responde `invalid-credential`.
class _AuthFalso extends MockFirebaseAuth {
  _AuthFalso()
    : super(
        mockUser: MockUser(uid: 'u1', email: _correo, isEmailVerified: true),
      );

  int intentos = 0;

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) {
    intentos++;
    if (email != _correo || password != _clave) {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    return super.signInWithEmailAndPassword(email: email, password: password);
  }
}

/// Monta la pantalla con el Auth simulado y lo devuelve para revisar si hubo
/// (o no) intento de inicio de sesión.
Future<_AuthFalso> _montar(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);

  final auth = _AuthFalso();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          AuthRepository(auth, FakeFirebaseFirestore()),
        ),
      ],
      child: const MaterialApp(home: LoginScreen()),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
  return auth;
}

Finder get _campoCorreo =>
    find.byKey(const Key('campo-correo'));
Finder get _campoClave => find.byKey(const Key('campo-clave'));

Future<void> _escribirYEnviar(
  WidgetTester tester, {
  required String correo,
  required String clave,
}) async {
  await tester.enterText(_campoCorreo, correo);
  await tester.enterText(_campoClave, clave);
  final boton = find.text('Iniciar sesión');
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  // Varios pump cortos: el fondo animado nunca "se asienta".
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('CP-1.1 ambos campos vacíos: pide correo y contraseña, no llama a Firebase',
      (tester) async {
    final auth = await _montar(tester);
    await _escribirYEnviar(tester, correo: '', clave: '');

    expect(find.text('Ingresa un correo válido'), findsOneWidget);
    expect(find.text('Mínimo 6 caracteres'), findsOneWidget);
    expect(auth.intentos, 0);
  });

  testWidgets('CP-1.2 correo correcto y contraseña vacía: pide la contraseña',
      (tester) async {
    final auth = await _montar(tester);
    await _escribirYEnviar(tester, correo: _correo, clave: '');

    expect(find.text('Ingresa un correo válido'), findsNothing);
    expect(find.text('Mínimo 6 caracteres'), findsOneWidget);
    expect(auth.currentUser, isNull);
  });

  testWidgets('CP-1.3 correo vacío con contraseña: pide el correo',
      (tester) async {
    final auth = await _montar(tester);
    await _escribirYEnviar(tester, correo: '', clave: _clave);

    expect(find.text('Ingresa un correo válido'), findsOneWidget);
    expect(find.text('Mínimo 6 caracteres'), findsNothing);
    expect(auth.currentUser, isNull);
  });

  testWidgets('CP-1.4 contraseña incorrecta: muestra "Correo o contraseña incorrectos."',
      (tester) async {
    final auth = await _montar(tester);
    await _escribirYEnviar(tester, correo: _correo, clave: 'Otra1234');

    expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
    expect(auth.intentos, 1);
    expect(auth.currentUser, isNull);
  });

  testWidgets('CP-1.5 credenciales correctas: inicia sesión sin mostrar error',
      (tester) async {
    final auth = await _montar(tester);
    await _escribirYEnviar(tester, correo: '  $_correo  ', clave: _clave);

    expect(auth.currentUser, isNotNull);
    expect(auth.currentUser!.email, _correo);
    expect(find.text('Correo o contraseña incorrectos.'), findsNothing);
    expect(find.text('Ocurrió un error. Intenta de nuevo.'), findsNothing);
  });

  testWidgets('CP-1.6 límite: contraseña de 5 caracteres se rechaza, 6 se acepta',
      (tester) async {
    final auth = await _montar(tester);
    await _escribirYEnviar(tester, correo: _correo, clave: '12345');
    expect(find.text('Mínimo 6 caracteres'), findsOneWidget);
    expect(auth.intentos, 0, reason: '5 caracteres no debe llegar a Firebase');

    await _escribirYEnviar(tester, correo: _correo, clave: '123456');
    expect(find.text('Mínimo 6 caracteres'), findsNothing);
    expect(auth.intentos, 1, reason: '6 caracteres sí pasa la validación');
  });
}
