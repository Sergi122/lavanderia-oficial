import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/contrato/datos/lavanderia_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui_mock.dart';
import 'landing_screen_web.dart';
import 'mapa_lavanderias_screen.dart';

/// Bienvenida en el celular: misma página que la web (estilo del login,
/// fondo claro, tarjetas blancas), sin la escena 3D.
class LandingScreen extends ConsumerWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (kIsWeb) return const LandingScreenWeb();

    final lavanderias = ref.watch(lavanderiasProvider);
    final scroll = ScrollController();
    final claveMapa = GlobalKey();

    return Scaffold(
      backgroundColor: AppTheme.fondo,
      body: SafeArea(
        child: Column(
          children: [
            // barra de arriba (como el nav de la web)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
              decoration: const BoxDecoration(
                color: AppTheme.fondo,
                border: Border(bottom: BorderSide(color: Mock.borde)),
              ),
              child: Row(
                children: [
                  const LogoGota(tam: 34),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('Unión de Lavanderías', style: Mock.fuerte),
                  ),
                  FilledButton(
                    onPressed: () => context.go('/login'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Iniciar sesión'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: scroll,
                padding: EdgeInsets.zero,
                children: [
                  // ---------- hero ----------
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 40, 20, 36),
                    child: Column(
                      children: [
                        const LogoGota(tam: 72),
                        const SizedBox(height: 22),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: Mock.borde),
                          ),
                          child: const Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: '● ',
                                  style: TextStyle(color: AppTheme.secondary),
                                ),
                                TextSpan(text: 'Pensada para La Paz'),
                              ],
                            ),
                            style: TextStyle(color: Mock.gris, fontSize: 13),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text.rich(
                          TextSpan(
                            children: [
                              const TextSpan(text: 'Tu ropa, en las '),
                              TextSpan(
                                text: 'mejores manos',
                                style: TextStyle(color: AppTheme.primary),
                              ),
                              const TextSpan(text: ' de La Paz.'),
                            ],
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppTheme.tinta,
                            fontSize: 34,
                            height: 1.12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.6,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Encuentra lavanderías verificadas cerca de ti, pide recojo a domicilio y sigue tu pedido en tiempo real hasta tu puerta.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Mock.gris,
                            fontSize: 16,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 26),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () => context.go('/login'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 15),
                            ),
                            child: const Text('Iniciar sesión / Registrarme'),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: () {
                              final c = claveMapa.currentContext;
                              if (c != null) {
                                Scrollable.ensureVisible(
                                  c,
                                  duration: const Duration(milliseconds: 500),
                                  curve: Curves.easeOut,
                                );
                              }
                            },
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppTheme.tinta,
                              side: const BorderSide(color: Mock.borde),
                              padding: const EdgeInsets.symmetric(vertical: 15),
                            ),
                            child: const Text('Ver lavanderías'),
                          ),
                        ),
                        const SizedBox(height: 32),
                        const Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 26,
                          runSpacing: 16,
                          children: [
                            _Dato('Verificadas', 'carnet + selfie en vivo'),
                            _Dato('En tiempo real', 'sigues cada etapa'),
                            _Dato('A domicilio', 'recojo y entrega'),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // ---------- mapa ----------
                  _Seccion(
                    key: claveMapa,
                    blanca: true,
                    eyebrow: 'Lavanderías de la red',
                    titulo: 'Verificadas y listas para recibir tu pedido.',
                    lede: 'Toca una lavandería para verla en el mapa.',
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: const MapaLavanderiasScreen(
                          embebido: true,
                          alto: 340,
                        ),
                      ),
                      const SizedBox(height: 14),
                      lavanderias.when(
                        loading: () => const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                        error: (_, _) => const Text(
                          'No pudimos cargar las lavanderías ahora.',
                          style: Mock.sub,
                        ),
                        data: (lista) => lista.isEmpty
                            ? const Text(
                                'Muy pronto se unirán las primeras lavanderías.',
                                style: Mock.sub,
                              )
                            : Column(
                                children: [
                                  for (final l in lista)
                                    _TarjetaLav(
                                      nombre: l.nombre,
                                      direccion: l.direccion,
                                      chips: l.servicios.take(4).toList(),
                                      domicilio: l.entregaDomicilio,
                                    ),
                                ],
                              ),
                      ),
                    ],
                  ),

                  // ---------- cómo funciona ----------
                  const _Seccion(
                    eyebrow: 'Cómo funciona',
                    titulo: 'De tu casa a la lavandería, y de vuelta.',
                    lede: 'Cuatro pasos, sin vueltas.',
                    children: [
                      _Paso(
                        1,
                        'Recibir',
                        'Eliges tu lavandería en el mapa y armas tu pedido. En el local, una foto y la IA clasifica tu ropa.',
                      ),
                      _Paso(
                        2,
                        'Procesar',
                        'Tu pedido avanza de Iniciado a Finalizado y nadie pierde el hilo.',
                      ),
                      _Paso(
                        3,
                        'Avisar',
                        'Una notificación en cada etapa y un comprobante digital al terminar.',
                      ),
                      _Paso(
                        4,
                        'Entregar',
                        'Un repartidor verificado te devuelve la ropa, con foto como comprobante.',
                      ),
                    ],
                  ),

                  // ---------- servicios ----------
                  const _Seccion(
                    blanca: true,
                    eyebrow: 'Lo que ofrecemos',
                    titulo: 'Todo lo que tu ropa necesita.',
                    lede: 'Con lavanderías verificadas de la red.',
                    children: [
                      _Tarjeta(
                        '🧺',
                        'Lavado y secado',
                        'Prendas de todos los días, listas en horas y con la calidad de siempre.',
                      ),
                      _Tarjeta(
                        '♨️',
                        'Planchado',
                        'Ropa impecable, doblada y lista para usar apenas la recibas.',
                      ),
                      _Tarjeta(
                        '🧥',
                        'Lavado en seco',
                        'Para las prendas que necesitan un cuidado especial y delicado.',
                      ),
                      _Tarjeta(
                        '🛵',
                        'Recojo y entrega',
                        'Un repartidor verificado pasa por tu ropa y te la devuelve en tu puerta.',
                      ),
                    ],
                  ),

                  // ---------- funciones ----------
                  const _Seccion(
                    eyebrow: 'Funciones',
                    titulo: 'Todo el ciclo del pedido, en una sola app.',
                    lede: 'Para clientes, empleados, repartidores y dueños.',
                    children: [
                      _Tarjeta(
                        '📷',
                        'Registro por foto',
                        'El empleado toma una foto y la IA propone el tipo de prenda. Si se equivoca, se corrige con un toque.',
                      ),
                      _Tarjeta(
                        '🔔',
                        'Seguimiento en vivo',
                        'Sabes en qué paso está tu pedido desde que lo reciben hasta que vuelve a tu puerta.',
                      ),
                      _Tarjeta(
                        '🛵',
                        'Entrega a domicilio',
                        'Solicitud de recojo y entrega, costo según la distancia y foto como comprobante.',
                      ),
                      _Tarjeta(
                        '🗺️',
                        'Mapa de lavanderías',
                        'Encuentra la lavandería verificada más cercana y pide desde el celular.',
                      ),
                      _Tarjeta(
                        '📊',
                        'Finanzas y reportes',
                        'Ingresos, gastos e insumos, con informes de facturación por rango de fechas en PDF.',
                      ),
                      _Tarjeta(
                        '🛡️',
                        'Identidad verificada',
                        'Cada lavandería, empleado y repartidor pasa por carnet + selfie en vivo antes de entrar a la red.',
                      ),
                    ],
                  ),

                  // ---------- quiénes somos ----------
                  const _Seccion(
                    blanca: true,
                    eyebrow: 'Quiénes somos',
                    titulo: 'Un equipo boliviano, una red de confianza.',
                    lede:
                        'Somos Los Asustadores, un equipo boliviano armando la red de lavanderías más confiable de La Paz. Conectamos lavanderías de barrio con quienes necesitan lavar ropa sin perder tiempo, y verificamos con documento y selfie en vivo a cada lavandería, empleado y repartidor antes de sumarlos.',
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _Rol('🧺 Cliente'),
                          _Rol('🧼 Empleado'),
                          _Rol('🛵 Repartidor'),
                          _Rol('🏪 Dueño'),
                        ],
                      ),
                      SizedBox(height: 16),
                      _Tarjeta(
                        '🛡️',
                        'Identidad verificada',
                        'Cada lavandería, empleado y repartidor pasa por carnet + selfie en vivo antes de entrar a la red.',
                      ),
                      _Tarjeta(
                        '📍',
                        'Pensada para La Paz',
                        'Cobertura local, con lavanderías reales de la ciudad, no una cadena genérica.',
                      ),
                      _Tarjeta(
                        '🔔',
                        'Seguimiento en vivo',
                        'Sabes en qué paso está tu pedido desde que lo recogen hasta que vuelve a tu puerta.',
                      ),
                    ],
                  ),

                  // ---------- únete ----------
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 36, 20, 20),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(22, 30, 22, 26),
                      decoration: BoxDecoration(
                        color: AppTheme.primary,
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            '¿Tienes tu propia lavandería o una moto para repartir?',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              height: 1.2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Únete a la red y empieza a recibir pedidos.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 20),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: () => context.go('/login'),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: AppTheme.primary,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                              ),
                              child: const Text('Únete a la red'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 8, 20, 30),
                    child: Text(
                      'Los Asustadores © 2026 · Escuela Militar de Ingeniería',
                      textAlign: TextAlign.center,
                      style: Mock.sub,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Seccion extends StatelessWidget {
  final String eyebrow;
  final String titulo;
  final String lede;
  final bool blanca;
  final List<Widget> children;
  const _Seccion({
    super.key,
    required this.eyebrow,
    required this.titulo,
    required this.lede,
    this.blanca = false,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 36, 20, 30),
      decoration: BoxDecoration(
        color: blanca ? Colors.white : AppTheme.fondo,
        border: blanca
            ? const Border.symmetric(horizontal: BorderSide(color: Mock.borde))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow.toUpperCase(),
            style: TextStyle(
              color: AppTheme.primary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            titulo,
            style: const TextStyle(
              color: AppTheme.tinta,
              fontSize: 25,
              height: 1.15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            lede,
            style: const TextStyle(color: Mock.gris, fontSize: 15, height: 1.5),
          ),
          const SizedBox(height: 20),
          ...children,
        ],
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  final String titulo;
  final String detalle;
  const _Dato(this.titulo, this.detalle);

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(titulo, style: Mock.fuerte),
      Text(detalle, style: Mock.sub),
    ],
  );
}

class _Tarjeta extends StatelessWidget {
  final String icono;
  final String titulo;
  final String texto;
  const _Tarjeta(this.icono, this.titulo, this.texto);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Mock.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Mock.azulSuave,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Text(icono, style: const TextStyle(fontSize: 20)),
          ),
          const SizedBox(height: 14),
          Text(titulo, style: Mock.fuerte.copyWith(fontSize: 17)),
          const SizedBox(height: 4),
          Text(
            texto,
            style: const TextStyle(color: Mock.gris, fontSize: 14, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _Paso extends StatelessWidget {
  final int n;
  final String titulo;
  final String texto;
  const _Paso(this.n, this.titulo, this.texto);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Mock.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: AppTheme.primary,
            child: Text(
              '$n',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(titulo, style: Mock.fuerte.copyWith(fontSize: 17)),
          const SizedBox(height: 4),
          Text(
            texto,
            style: const TextStyle(color: Mock.gris, fontSize: 14, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _TarjetaLav extends StatelessWidget {
  final String nombre;
  final String direccion;
  final List<String> chips;
  final bool domicilio;
  const _TarjetaLav({
    required this.nombre,
    required this.direccion,
    required this.chips,
    required this.domicilio,
  });

  @override
  Widget build(BuildContext context) {
    Widget chip(String t, {bool verde = false}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: verde ? const Color(0xFFDDF5F3) : Mock.azulSuave,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        t,
        style: TextStyle(
          fontSize: 12,
          color: verde ? const Color(0xFF0B7F7E) : AppTheme.primary,
        ),
      ),
    );
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Mock.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(nombre, style: Mock.fuerte),
          const SizedBox(height: 2),
          Text('📍 ${direccion.isEmpty ? 'La Paz' : direccion}', style: Mock.sub),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in chips) chip(c),
              if (domicilio) chip('Entrega a domicilio', verde: true),
            ],
          ),
        ],
      ),
    );
  }
}

class _Rol extends StatelessWidget {
  final String texto;
  const _Rol(this.texto);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: AppTheme.fondo,
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: Mock.borde),
    ),
    child: Text(texto, style: const TextStyle(fontWeight: FontWeight.w500)),
  );
}
