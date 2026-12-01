import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/ui_mock.dart';

import '../../../core/legal/legal_screens.dart';
import '../../../core/legal/textos_legales.dart';
import '../../../core/sesion/auth_repository.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController();

  bool _esRegistro = false;
  bool _aceptaTerminos = false;
  bool _cargando = false;
  bool _verContrasena = false;
  String? _error;

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _telefonoCtrl.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (!_formKey.currentState!.validate()) return;
    if (_esRegistro && !_aceptaTerminos) {
      setState(
        () => _error = 'Para crear tu cuenta debes aceptar la política de privacidad y los términos.',
      );
      return;
    }
    setState(() {
      _cargando = true;
      _error = null;
    });

    final repo = ref.read(authRepositoryProvider);
    try {
      if (_esRegistro) {
        await repo.registrar(
          nombre: _nombreCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
          telefono: _telefonoCtrl.text.trim(),
          versionTerminos: kVersionTerminos,
        );
      } else {
        await repo.iniciarSesion(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _error = _mensajeError(e.code));
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _recuperarContrasena() async {
    final emailCtrl = TextEditingController(text: _emailCtrl.text.trim());
    final email = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Recuperar contraseña'),
        content: TextField(
          controller: emailCtrl,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Tu correo electrónico'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(emailCtrl.text.trim()),
            child: const Text('Enviar enlace'),
          ),
        ],
      ),
    );
    if (email == null || email.isEmpty || !mounted) return;
    try {
      await ref.read(authRepositoryProvider).enviarCorreoRecuperacion(email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Te enviamos un enlace para recuperar tu contraseña a $email',
            ),
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_mensajeError(e.code))));
      }
    }
  }

  Future<void> _continuarConGoogle() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).iniciarSesionConGoogle();
    } on FirebaseAuthException catch (e) {
      setState(() => _error = _mensajeError(e.code));
    } catch (_) {
      setState(() => _error = 'No se pudo iniciar sesión con Google.');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  String _mensajeError(String code) {
    switch (code) {
      case 'user-not-found':
        return 'No existe una cuenta con ese correo.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Correo o contraseña incorrectos.';
      case 'email-already-in-use':
        return 'Ese correo ya está registrado.';
      case 'weak-password':
        return 'La contraseña debe tener al menos 6 caracteres.';
      case 'invalid-email':
        return 'El correo no es válido.';
      default:
        return 'Ocurrió un error. Intenta de nuevo.';
    }
  }

  InputDecoration _deco(String pista, IconData icono, {Widget? sufijo}) {
    return InputDecoration(
      hintText: pista,
      hintStyle: const TextStyle(color: Mock.grisClaro),
      prefixIcon: Icon(icono, size: 21, color: Mock.gris),
      suffixIcon: sufijo,
      suffixIconColor: Mock.gris,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: Mock.borde),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: Mock.borde),
      ),
    );
  }

  Widget _campo(String etiqueta, Widget campo) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: CampoMock(etiqueta: etiqueta, child: campo),
  );

  Widget _formulario(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_esRegistro)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Regístrate para pedir recojos y seguir tus pedidos en tiempo real.',
                style: TextStyle(color: Mock.gris, fontSize: 14, height: 1.4),
              ),
            )
          else
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Bienvenido de nuevo',
                style: TextStyle(
                  color: Mock.tinta,
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                ),
              ),
            ),
          if (_esRegistro)
            _campo(
              'Nombre completo',
              TextFormField(
                controller: _nombreCtrl,
                decoration: _deco(
                  'Tu nombre y apellidos',
                  Icons.person_outline,
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Ingresa tu nombre'
                    : null,
              ),
            ),
          _campo(
            'Correo electrónico',
            TextFormField(
              key: const Key('campo-correo'),
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: _deco('tucorreo@gmail.com', Icons.mail_outline),
              validator: (v) => (v == null || !v.contains('@'))
                  ? 'Ingresa un correo válido'
                  : null,
            ),
          ),
          _campo(
            'Contraseña',
            TextFormField(
              key: const Key('campo-clave'),
              controller: _passwordCtrl,
              obscureText: !_verContrasena,
              decoration: _deco(
                _esRegistro ? '6 caracteres o más' : 'Tu contraseña',
                Icons.lock_outline,
                sufijo: IconButton(
                  tooltip: _verContrasena
                      ? 'Ocultar contraseña'
                      : 'Ver contraseña',
                  icon: Icon(
                    _verContrasena
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                  onPressed: () =>
                      setState(() => _verContrasena = !_verContrasena),
                ),
              ),
              validator: (v) =>
                  (v == null || v.length < 6) ? 'Mínimo 6 caracteres' : null,
            ),
          ),
          if (!_esRegistro)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _cargando ? null : _recuperarContrasena,
                style: TextButton.styleFrom(
                  foregroundColor: Mock.azul,
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text(
                  '¿Olvidaste tu contraseña?',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
            ),
          if (_esRegistro) ...[
            _campo(
              'Celular (opcional)',
              TextFormField(
                controller: _telefonoCtrl,
                keyboardType: TextInputType.phone,
                decoration: _deco('7×× ×× ×××', Icons.phone_outlined),
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: _aceptaTerminos,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                  onChanged: (v) =>
                      setState(() => _aceptaTerminos = v ?? false),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: TextoAceptoTerminos(
                      color: Mock.tinta,
                      colorEnlace: Mock.azul,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Mock.rojoSuave,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                _error!,
                style: const TextStyle(color: Mock.rojo, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ),
          ],
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _cargando ? null : _enviar,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              textStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            child: _cargando
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(_esRegistro ? 'Registrarme' : 'Iniciar sesión'),
          ),
          if (!_esRegistro) ...[
            const SizedBox(height: 14),
            const Row(
              children: [
                Expanded(child: Divider(color: Mock.borde)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text('o', style: TextStyle(color: Mock.gris)),
                ),
                Expanded(child: Divider(color: Mock.borde)),
              ],
            ),
          ],
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _cargando ? null : _continuarConGoogle,
            icon: const _LogoG(),
            label: Text(
              _esRegistro ? 'Registrarme con Google' : 'Continuar con Google',
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: Mock.tinta,
              backgroundColor: Colors.white,
              side: const BorderSide(color: Mock.borde),
              padding: const EdgeInsets.symmetric(vertical: 15),
              textStyle: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _esRegistro ? '¿Ya tienes cuenta? ' : '¿No tienes cuenta? ',
                style: const TextStyle(color: Mock.gris, fontSize: 14),
              ),
              GestureDetector(
                onTap: _cargando ? null : _cambiarModo,
                child: Text(
                  _esRegistro ? 'Inicia sesión' : 'Regístrate',
                  style: TextStyle(
                    color: Mock.azul,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _cambiarModo() => setState(() {
    _esRegistro = !_esRegistro;
    _error = null;
  });

  Widget _marca() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const LogoGota(tam: 72)
            .animate()
            .fadeIn(duration: 400.ms)
            .scale(begin: const Offset(0.7, 0.7)),
        const SizedBox(height: 14),
        const Text(
          'Unión de Lavanderías',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Mock.tinta,
            fontWeight: FontWeight.w800,
            fontSize: 24,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Tu ropa, en las mejores manos de La Paz.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Mock.gris, fontSize: 14),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _esRegistro
          ? BarraMock(titulo: 'Crear cuenta', onAtras: _cambiarModo)
          : null,
      body: SafeArea(
        top: !_esRegistro,
        child: Stack(
          children: [
            Align(
              alignment: _esRegistro ? Alignment.topCenter : Alignment.center,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!_esRegistro) ...[
                        const SizedBox(height: 24),
                        _marca(),
                        const SizedBox(height: 26),
                      ],
                      _formulario(context)
                          .animate()
                          .fadeIn(delay: 100.ms, duration: 400.ms),
                    ],
                  ),
                ),
              ),
            ),
            if (kIsWeb && !_esRegistro)
              Positioned(
                top: 8,
                left: 8,
                child: TextButton.icon(
                  onPressed: () =>
                      launchUrl(Uri.parse('/'), webOnlyWindowName: '_self'),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('Volver al inicio'),
                  style: TextButton.styleFrom(foregroundColor: Mock.gris),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// «G» de Google con sus cuatro colores.
class _LogoG extends StatelessWidget {
  const _LogoG();

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (r) => const SweepGradient(
        colors: [
          Color(0xFFEA4335),
          Color(0xFFFBBC05),
          Color(0xFF34A853),
          Color(0xFF4285F4),
          Color(0xFFEA4335),
        ],
        stops: [0.0, 0.3, 0.55, 0.8, 1.0],
      ).createShader(r),
      child: const Text(
        'G',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: 20,
        ),
      ),
    );
  }
}
