import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../contrato/modelos/app_user.dart';

/// Un botón del menú del módulo (pantalla /modulo). `ruta` puede llevar
/// `{rol}`, que se cambia por el prefijo del rol que navega (/admin, /empleado…).
class EntradaModulo {
  final String titulo;
  final String ruta;
  final IconData icono;
  final Set<UserRole> roles;
  const EntradaModulo(this.titulo, this.ruta, this.icono, this.roles);

  String rutaPara(UserRole rol) => ruta.replaceAll('{rol}', prefijoRol(rol));
}

/// Un módulo del documento (Sprint S1…S10): trae sus propias rutas. La app completa
/// (main.dart) junta los diez; cada `main_<modulo>.dart` junta solo el suyo
/// (más S1, que pone el inicio de sesión).
class Modulo {
  final int numero;
  final String id;
  final String nombre;
  final String responsable;
  final List<RouteBase> rutas;
  final List<EntradaModulo> entradas;
  const Modulo({
    required this.numero,
    required this.id,
    required this.nombre,
    required this.responsable,
    required this.rutas,
    this.entradas = const [],
  });

  String get etiqueta => 'S$numero · $nombre';
}

String prefijoRol(UserRole rol) => switch (rol) {
  UserRole.cliente => 'cliente',
  UserRole.empleado => 'empleado',
  UserRole.admin => 'admin',
  UserRole.repartidor => 'repartidor',
  UserRole.superadmin => 'superadmin',
};

/// Módulos con los que arrancó esta app. Lo fija cada main_*.dart.
final modulosActivosProvider = Provider<List<Modulo>>(
  (ref) => throw UnimplementedError('arrancarApp() define los módulos'),
);

/// Módulo que se está presentando (null = app completa).
final moduloPresentadoProvider = Provider<Modulo?>((ref) => null);

/// Rutas que existen en esta app (las de los módulos activos). Sirve para
/// mostrar un botón que abre otro módulo solo si ese módulo está presente;
/// así un módulo corrido solo no enseña botones que llevan a «otro módulo».
class RutasActivas {
  /// null = no se sabe qué módulos hay (p. ej. en una prueba): todo vale.
  final Set<String>? _rutas;
  const RutasActivas(this._rutas);

  bool tiene(String ruta) => _rutas == null || _rutas.contains(ruta);
}

Set<String> _juntarRutas(List<RouteBase> rutas, String base) {
  final salida = <String>{};
  for (final r in rutas) {
    var hijaBase = base;
    if (r is GoRoute) {
      final p = r.path.startsWith('/')
          ? r.path
          : '${base.endsWith('/') ? base : '$base/'}${r.path}';
      salida.add(p);
      hijaBase = p;
    }
    salida.addAll(_juntarRutas(r.routes, hijaBase));
  }
  return salida;
}

final rutasActivasProvider = Provider<RutasActivas>((ref) {
  try {
    final modulos = ref.watch(modulosActivosProvider);
    return RutasActivas({
      for (final m in modulos) ..._juntarRutas(m.rutas, ''),
    });
  } catch (_) {
    return const RutasActivas(null);
  }
});
