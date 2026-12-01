import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../arranque/modulo.dart';

import '../contrato/modelos/app_user.dart';
import '../sesion/auth_repository.dart';
import '../widgets/ui_mock.dart';

/// Un enlace de la barra lateral web.
typedef ItemMarco = ({IconData icono, String texto, VoidCallback onTap});

/// Marco web de los mockups (WF-11…WF-18): barra lateral blanca con el logo
/// «Unión de Lavanderías», los enlaces del rol, la tarjeta del usuario abajo
/// y, a la derecha, el título grande de la página. En pantallas angostas
/// (celular) se vuelve una pantalla normal con la barra «‹ título».
class MarcoWeb extends ConsumerWidget {
  final String titulo;
  final String? subtitulo;
  final List<ItemMarco> items;
  final int actual;
  final Widget child;
  final List<Widget> acciones;

  /// Si el contenido ya trae su propio scroll y relleno (listas, pestañas).
  final bool cuerpoLibre;

  const MarcoWeb({
    super.key,
    required this.titulo,
    this.subtitulo,
    required this.items,
    required this.actual,
    required this.child,
    this.acciones = const [],
    this.cuerpoLibre = true,
  });

  static const anchoMinimo = 900.0;

  static String _rol(UserRole? r) => switch (r) {
    UserRole.admin => 'Admin',
    UserRole.superadmin => 'Superadmin · plataforma',
    UserRole.empleado => 'Empleado',
    UserRole.repartidor => 'Repartidor',
    _ => 'Cliente',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ancho = MediaQuery.sizeOf(context).width >= anchoMinimo;
    if (!ancho) {
      final circulos = acciones.whereType<BotonCirculo>().toList();
      final otros = acciones.where((a) => a is! BotonCirculo).toList();
      return Scaffold(
        appBar: BarraMock(
          titulo: titulo,
          accion: circulos.isEmpty ? null : circulos.first,
        ),
        body: otros.isEmpty
            ? child
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Wrap(spacing: 8, children: otros),
                    ),
                  ),
                  Expanded(child: child),
                ],
              ),
      );
    }
    final yo = ref.watch(currentAppUserProvider).valueOrNull;
    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 250,
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(right: BorderSide(color: Mock.borde)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: Row(
                    children: [
                      LogoGota(tam: 40),
                      SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Unión de', style: Mock.sub),
                          Text(
                            'Lavanderías',
                            style: TextStyle(
                              color: Mock.tinta,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),
                for (var i = 0; i < items.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Material(
                      color: i == actual ? Mock.azulSuave : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: i == actual ? null : items[i].onTap,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                items[i].icono,
                                size: 21,
                                color: i == actual ? Mock.azul : Mock.gris,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  items[i].texto,
                                  style: TextStyle(
                                    color: i == actual ? Mock.azul : Mock.gris,
                                    fontWeight: i == actual
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    fontSize: 14.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F6FC),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Iniciales(yo?.nombre ?? '', tam: 38),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              yo?.nombre ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Mock.tinta,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              _rol(yo?.role),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Mock.sub.copyWith(fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cerrar sesión',
                        onPressed: () =>
                            ref.read(authRepositoryProvider).cerrarSesion(),
                        icon: const Icon(
                          Icons.logout_rounded,
                          color: Mock.gris,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(36, 30, 36, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              titulo,
                              style: Mock.titulo.copyWith(fontSize: 28),
                            ),
                            if (subtitulo != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  subtitulo!,
                                  style: Mock.sub.copyWith(fontSize: 14),
                                ),
                              ),
                          ],
                        ),
                      ),
                      for (final a in acciones) ...[
                        const SizedBox(width: 10),
                        a,
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: cuerpoLibre
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: child,
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(36, 0, 36, 30),
                          child: child,
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Enlaces del admin de una lavandería. La ciudad 3D sigue siendo su inicio.
/// Solo salen los de los módulos que están en esta app.
const _enlacesAdmin = [
  (ruta: '/admin', icono: Icons.view_in_ar_outlined, texto: 'Ciudad 3D'),
  (
    ruta: '/admin/editar',
    icono: Icons.sell_outlined,
    texto: 'Servicios y precios',
  ),
  (
    ruta: '/admin/empleados',
    icono: Icons.people_alt_outlined,
    texto: 'Empleados',
  ),
  (
    ruta: '/admin/finanzas',
    icono: Icons.account_balance_wallet_outlined,
    texto: 'Finanzas',
  ),
  (
    ruta: '/admin/clientes',
    icono: Icons.star_outline_rounded,
    texto: 'Clientes',
  ),
];

/// Marco web del admin; [ruta] marca la página actual.
class MarcoAdmin extends ConsumerWidget {
  final String ruta;
  final String titulo;
  final String? subtitulo;
  final Widget child;
  final List<Widget> acciones;
  final bool cuerpoLibre;
  const MarcoAdmin({
    super.key,
    required this.ruta,
    required this.titulo,
    this.subtitulo,
    required this.child,
    this.acciones = const [],
    this.cuerpoLibre = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rutas = ref.watch(rutasActivasProvider);
    final visibles = [
      for (final e in _enlacesAdmin)
        if (rutas.tiene(e.ruta)) e,
    ];
    return MarcoWeb(
      titulo: titulo,
      subtitulo: subtitulo,
      acciones: acciones,
      cuerpoLibre: cuerpoLibre,
      actual: visibles.indexWhere((e) => e.ruta == ruta),
      items: [
        for (final e in visibles)
          (icono: e.icono, texto: e.texto, onTap: () => context.go(e.ruta)),
      ],
      child: child,
    );
  }
}
