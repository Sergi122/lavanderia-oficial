// Capturas del video de defensa del Sprint 1 · Gestión de cuentas de usuario.
// VIDEO_DIR=/ruta flutter test test/video/s1_cuentas_video_test.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:laundry_app/modulos/cuentas/pantallas/completar_perfil_screen.dart';
import 'package:laundry_app/modulos/cuentas/pantallas/cuenta_suspendida_screen.dart';
import 'package:laundry_app/modulos/cuentas/pantallas/login_screen.dart';
import 'package:laundry_app/modulos/cuentas/pantallas/perfil_screen.dart';
import 'gen/verificar_correo_copia.dart';
import 'api_codigo_falsa.dart';
import 'package:laundry_app/modulos/cuentas/datos/codigo_correo_api.dart';
import 'package:laundry_app/modulos/localizacion/pantallas/client_home_screen.dart';
import 'package:laundry_app/modulos/localizacion/pantallas/landing_screen.dart';
import 'package:laundry_app/modulos/lavanderia/pantallas/admin_home_screen.dart';
import 'package:laundry_app/modulos/plataforma/pantallas/superadmin_home_screen.dart';
import 'package:laundry_app/modulos/procesamiento/pantallas/employee_home_screen.dart';
import 'package:laundry_app/modulos/reparto/pantallas/repartidor_home_screen.dart';

import 'captura_video.dart';

const _login = [
  'Bienvenido de nuevo', 'Correo electrónico', 'Contraseña',
  '¿Olvidaste tu contraseña?', 'Iniciar sesión', 'Continuar con Google', 'Regístrate',
];
const _registro = [
  'Nombre completo', 'Correo electrónico', 'Contraseña', 'Celular (opcional)',
  'Tengo 18 años', 'Registrarme', 'Inicia sesión',
];

Future<void> _llenarRegistro(WidgetTester t, {String correo = 'ana@correo.com'}) async {
  await t.tap(find.text('Regístrate'));
  await pumpVarias(t, 3);
  final campos = find.byType(TextFormField);
  await t.enterText(campos.at(0), 'Ana Quispe');
  await t.enterText(campos.at(1), correo);
  await t.enterText(campos.at(2), 'secreta123');
  await pumpVarias(t, 2);
}

Future<void> _tocarTexto(WidgetTester t, String s) async {
  final f = find.text(s).last;
  await t.ensureVisible(f);
  await pumpVarias(t, 2);
  await t.tap(f);
  await pumpVarias(t, 4);
}

void main() {
  setUpAll(cargarFuentesVideo);
  final skip = sinCarpetaVideo;

  testWidgets('s1_bienvenida', skip: skip, (t) async {
    await capturarVideo(t, 's1_bienvenida', const LandingScreen(),
        uid: 'nadie', textos: ['Iniciar sesión / Registrarme']);
  });
  testWidgets('s1_login', skip: skip, (t) async {
    await capturarVideo(t, 's1_login', const LoginScreen(), uid: 'nadie', textos: _login);
  });
  testWidgets('s1_registro', skip: skip, (t) async {
    await capturarVideo(t, 's1_registro', const LoginScreen(), uid: 'nadie',
        textos: _registro, accion: (t) async {
      await t.tap(find.text('Regístrate'));
    });
  });
  testWidgets('s1_registro_errores', skip: skip, (t) async {
    await capturarVideo(t, 's1_registro_errores', const LoginScreen(), uid: 'nadie',
        textos: ['Ingresa tu nombre', 'Ingresa un correo válido', 'Mínimo 6 caracteres', 'Registrarme'],
        accion: (t) async {
      await t.tap(find.text('Regístrate'));
      await pumpVarias(t, 3);
      await _tocarTexto(t, 'Registrarme');
      await t.scrollUntilVisible(find.text('Nombre completo'), -200,
          scrollable: find.byType(Scrollable).first);
    });
  });
  testWidgets('s1_registro_terminos', skip: skip, (t) async {
    await capturarVideo(t, 's1_registro_terminos', const LoginScreen(), uid: 'nadie',
        textos: ['debes aceptar', 'Tengo 18 años', 'Registrarme'], accion: (t) async {
      await _llenarRegistro(t);
      await _tocarTexto(t, 'Registrarme');
    });
  });
  testWidgets('s1_correo_existe', skip: skip, (t) async {
    final auth = MockFirebaseAuth();
    whenCalling(Invocation.method(#createUserWithEmailAndPassword, null))
        .on(auth)
        .thenThrow(FirebaseAuthException(code: 'email-already-in-use'));
    await capturarVideo(t, 's1_correo_existe', const LoginScreen(), uid: 'nadie',
        auth: auth, textos: ['Ese correo ya está registrado', 'Inicia sesión', 'Registrarme'],
        accion: (t) async {
      await _llenarRegistro(t);
      await t.tap(find.byType(Checkbox));
      await pumpVarias(t, 2);
      await _tocarTexto(t, 'Registrarme');
    });
  });
  testWidgets('s1_credenciales_mal', skip: skip, (t) async {
    final auth = MockFirebaseAuth();
    whenCalling(Invocation.method(#signInWithEmailAndPassword, null))
        .on(auth)
        .thenThrow(FirebaseAuthException(code: 'invalid-credential'));
    await capturarVideo(t, 's1_credenciales_mal', const LoginScreen(), uid: 'nadie',
        auth: auth, textos: ['Correo o contraseña incorrectos', 'Iniciar sesión', '¿Olvidaste tu contraseña?'],
        accion: (t) async {
      final campos = find.byType(TextFormField);
      await t.enterText(campos.at(0), 'ana@correo.com');
      await t.enterText(campos.at(1), 'otraclave');
      await pumpVarias(t, 2);
      await _tocarTexto(t, 'Iniciar sesión');
    });
  });
  testWidgets('s1_recuperar', skip: skip, (t) async {
    await capturarVideo(t, 's1_recuperar', const LoginScreen(), uid: 'nadie',
        textos: ['Recuperar contraseña', 'Tu correo electrónico', 'Enviar enlace', 'Cancelar'],
        accion: (t) async {
      await t.tap(find.text('¿Olvidaste tu contraseña?'));
    });
  });
  testWidgets('s1_verificar', skip: skip, (t) async {
    final auth = MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(uid: 'cli', email: 'ana@correo.com', isEmailVerified: false),
    );
    await capturarVideo(t, 's1_verificar', const VerificarCorreoScreen(), uid: 'cli',
        auth: auth,
        textos: ['código', 'Reenviar código', 'Cerrar sesión', 'ana@correo.com'],
        accion: (t) async {
      await pumpVarias(t, 4);
      final re = find.text('Enviar código de nuevo');
      if (re.evaluate().isNotEmpty) {
        await t.tap(re);
        await pumpVarias(t, 6);
      }
      final campo = find.byType(EditableText);
      if (campo.evaluate().isNotEmpty) {
        await t.enterText(campo.first, '482');
        await pumpVarias(t, 4);
      }
    });
  });
  testWidgets('s1_verificar_error', skip: skip, (t) async {
    ApiCodigoFalsa.resultado = ResultadoCodigo.vencido;
    final auth = MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(uid: 'cli', email: 'ana@correo.com', isEmailVerified: false),
    );
    await capturarVideo(t, 's1_verificar_error', const VerificarCorreoScreen(), uid: 'cli',
        auth: auth, textos: ['venció', 'Reenviar código', 'Cerrar sesión'],
        accion: (t) async {
      await pumpVarias(t, 4);
      await t.enterText(find.byType(EditableText).first, '482913');
      await pumpVarias(t, 8);
    });
  });
  testWidgets('s1_suspendida', skip: skip, (t) async {
    await capturarVideo(t, 's1_suspendida', const CuentaSuspendidaScreen(), uid: 'cli',
        textos: ['Cuenta suspendida', 'Cerrar sesión']);
  });
  testWidgets('s1_completar', skip: skip, (t) async {
    await capturarVideo(t, 's1_completar', const CompletarPerfilScreen(), uid: 'cli',
        tam: const Size(390, 1000),
        textos: ['Nombres', 'Apellidos', 'Ana Lucía', 'Quispe Mamani', 'Calle, número y zona', 'Guardar y continuar']);
  });
  testWidgets('s1_perfil', skip: skip, (t) async {
    await capturarVideo(t, 's1_perfil', const PerfilScreen(), uid: 'cli',
        tam: const Size(390, 1400),
        textos: ['Editar mis datos', 'Mi casa', 'Cambiar', 'Cerrar sesión', 'Eliminar mi cuenta']);
  });
  testWidgets('s1_eliminar', skip: skip, (t) async {
    await capturarVideo(t, 's1_eliminar', const PerfilScreen(), uid: 'cli',
        tam: const Size(390, 1400),
        textos: ['¿Eliminar tu cuenta?', 'Se borran', 'Cancelar', 'Eliminar'],
        accion: (t) async {
      await _tocarTexto(t, 'Eliminar mi cuenta');
    });
  });
  // RF-04: la pantalla de inicio que abre cada rol.
  testWidgets('s1_rol_cliente', skip: skip, (t) async {
    await capturarVideo(t, 's1_rol_cliente', const ClientHomeScreen(), uid: 'cli',
        accion: (t) async {
      final re = find.text('Reintentar');
      if (re.evaluate().isNotEmpty) await t.tap(re.first);
    });
  });
  testWidgets('s1_rol_empleado', skip: skip, (t) async {
    await capturarVideo(t, 's1_rol_empleado', const EmployeeHomeScreen(), uid: 'emp');
  });
  testWidgets('s1_rol_repartidor', skip: skip, (t) async {
    await capturarVideo(t, 's1_rol_repartidor', const RepartidorHomeScreen(), uid: 'rep');
  });
  testWidgets('s1_rol_admin', skip: skip, (t) async {
    await capturarVideo(t, 's1_rol_admin', const AdminHomeScreen(), uid: 'adm', tam: tamWeb);
  });
  testWidgets('s1_rol_superadmin', skip: skip, (t) async {
    await capturarVideo(t, 's1_rol_superadmin', const SuperadminHomeScreen(), uid: 'sa', tam: tamWeb);
  });
}
