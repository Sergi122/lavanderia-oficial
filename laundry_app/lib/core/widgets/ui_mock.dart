import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Piezas visuales de los mockups de Figma (archivo RKmHlL0MytRyJQypl1AvEh):
/// fondo claro, tarjetas blancas con borde suave, píldoras de estado con
/// punto, chips de filtro, contadores − n + y botones redondos blancos.
/// Marca «usa el color del tema» para parámetros que no pueden tener un valor
/// variable por defecto (el admin puede cambiar el color de su app).
const colorDelTema = Color(0x00010203);

extension ColorDelTema on Color {
  Color get delTema => this == colorDelTema ? AppTheme.primary : this;
}

class Mock {
  static const tinta = AppTheme.tinta;
  static const gris = Color(0xFF5B6B80);
  static const grisClaro = Color(0xFF8A97A8);
  static const borde = Color(0xFFDCE6F2);
  static Color get azul => AppTheme.primary;
  static Color get azulSuave =>
      Color.lerp(Colors.white, AppTheme.primary, 0.14)!;
  static const verde = AppTheme.secondary;
  static const verdeSuave = Color(0xFFDDF3EF);
  static const naranja = Color(0xFFF59E0B);
  static const naranjaSuave = Color(0xFFFEF3DC);
  static const rojo = Color(0xFFE5484D);
  static const rojoSuave = Color(0xFFFCE4E4);
  static const exito = Color(0xFF1F9D57);
  static const exitoSuave = Color(0xFFDDF3E6);

  static const titulo = TextStyle(
    color: tinta,
    fontWeight: FontWeight.w800,
    fontSize: 24,
    height: 1.15,
  );
  static const seccion = TextStyle(
    color: tinta,
    fontWeight: FontWeight.w700,
    fontSize: 16,
  );
  static const fuerte = TextStyle(
    color: tinta,
    fontWeight: FontWeight.w700,
    fontSize: 15,
  );
  static const sub = TextStyle(color: gris, fontSize: 12.5);
  static const etiqueta = TextStyle(
    color: gris,
    fontSize: 13,
    fontWeight: FontWeight.w500,
  );
}

/// Botón redondo blanco con borde (atrás, campana, teléfono, filtro).
class BotonCirculo extends StatelessWidget {
  final IconData icono;
  final VoidCallback? onTap;
  final String? tooltip;
  final double tam;
  final Color? color;
  const BotonCirculo({
    super.key,
    required this.icono,
    this.onTap,
    this.tooltip,
    this.tam = 40,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final b = Material(
      color: Colors.white,
      shape: const CircleBorder(side: BorderSide(color: Mock.borde)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: tam,
          height: tam,
          child: Icon(icono, size: tam * 0.5, color: color ?? Mock.tinta),
        ),
      ),
    );
    return tooltip == null ? b : Tooltip(message: tooltip!, child: b);
  }
}

/// Barra superior de las pantallas internas: «‹» redondo, título centrado y
/// una acción redonda opcional a la derecha.
class BarraMock extends StatelessWidget implements PreferredSizeWidget {
  final String titulo;
  final Widget? accion;
  final bool atras;
  final VoidCallback? onAtras;
  const BarraMock({
    super.key,
    required this.titulo,
    this.accion,
    this.atras = true,
    this.onAtras,
  });

  @override
  Size get preferredSize => const Size.fromHeight(68);

  @override
  Widget build(BuildContext context) {
    final puedeVolver = atras && (onAtras != null || Navigator.canPop(context));
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: 68,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              SizedBox(
                width: 44,
                child: puedeVolver
                    ? BotonCirculo(
                        icono: Icons.chevron_left_rounded,
                        tooltip: 'Volver',
                        onTap: onAtras ?? () => Navigator.maybePop(context),
                      )
                    : null,
              ),
              Expanded(
                child: Text(
                  titulo,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Mock.tinta,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
              ),
              SizedBox(width: 44, child: accion),
            ],
          ),
        ),
      ),
    );
  }
}

/// Encabezado de los inicios móviles: «Hola, Ana» grande y oscuro, una línea
/// gris debajo y acciones a la derecha (campana, avatar, switch…).
class EncabezadoMock extends StatelessWidget {
  final String? antetitulo;
  final String titulo;
  final Widget? subtitulo;
  final List<Widget> acciones;
  const EncabezadoMock({
    super.key,
    this.antetitulo,
    required this.titulo,
    this.subtitulo,
    this.acciones = const [],
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (antetitulo != null)
                    Text(antetitulo!, style: Mock.sub.copyWith(fontSize: 13)),
                  Text(
                    titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Mock.titulo.copyWith(fontSize: 22),
                  ),
                  if (subtitulo != null)
                    DefaultTextStyle.merge(style: Mock.sub, child: subtitulo!),
                ],
              ),
            ),
            for (final a in acciones) ...[const SizedBox(width: 8), a],
          ],
        ),
      ),
    );
  }
}

/// Tarjeta blanca de los mockups.
class TarjetaMock extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final bool resaltada;
  const TarjetaMock({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.resaltada = false,
  });

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(20);
    return Material(
      color: color ?? Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: radio,
        side: BorderSide(
          color: resaltada ? Mock.azul : Mock.borde,
          width: resaltada ? 1.4 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Píldora de estado con punto: «● Lavando», «● Pendiente».
class PildoraEstado extends StatelessWidget {
  final String texto;
  final Color color;
  final Color? fondo;
  final bool punto;
  final IconData? icono;
  const PildoraEstado(
    this.texto, {
    super.key,
    this.color = colorDelTema,
    this.fondo,
    this.punto = true,
    this.icono,
  });

  @override
  Widget build(BuildContext context) {
    final color = this.color.delTema;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: fondo ?? color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[
            Icon(icono, size: 13, color: color),
            const SizedBox(width: 5),
          ] else if (punto) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            texto,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

/// Fila de chips de filtro: el elegido azul lleno, los demás blancos.
class ChipsMock extends StatelessWidget {
  final List<String> opciones;
  final int elegido;
  final ValueChanged<int> onElegir;
  final bool desplazable;
  const ChipsMock({
    super.key,
    required this.opciones,
    required this.elegido,
    required this.onElegir,
    this.desplazable = true,
  });

  @override
  Widget build(BuildContext context) {
    final chips = [
      for (var i = 0; i < opciones.length; i++)
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChipMock(
            texto: opciones[i],
            elegido: i == elegido,
            onTap: () => onElegir(i),
          ),
        ),
    ];
    if (!desplazable) return Wrap(runSpacing: 8, children: chips);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: chips),
    );
  }
}

class ChipMock extends StatelessWidget {
  final String texto;
  final bool elegido;
  final VoidCallback? onTap;
  const ChipMock({
    super.key,
    required this.texto,
    this.elegido = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: elegido ? Mock.azul : Colors.white,
      shape: StadiumBorder(
        side: BorderSide(color: elegido ? Mock.azul : Mock.borde),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            texto,
            style: TextStyle(
              color: elegido ? Colors.white : Mock.tinta,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}

/// Recuadro de dato de color: «12 / Recibidos».
class DatoMock extends StatelessWidget {
  final String valor;
  final String etiqueta;
  final Color color;
  final Color? fondo;
  final IconData? icono;
  const DatoMock({
    super.key,
    required this.valor,
    required this.etiqueta,
    this.color = colorDelTema,
    this.fondo,
    this.icono,
  });

  @override
  Widget build(BuildContext context) {
    final color = this.color.delTema;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: fondo ?? color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icono != null) ...[
            Icon(icono, color: color, size: 20),
            const SizedBox(height: 4),
          ],
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              valor,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: 24,
              ),
            ),
          ),
          Text(
            etiqueta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

/// Contador − n + de los mockups (pedido, recepción, IA).
class ContadorMock extends StatelessWidget {
  final String valor;
  final VoidCallback? onMenos;
  final VoidCallback? onMas;
  const ContadorMock({
    super.key,
    required this.valor,
    this.onMenos,
    this.onMas,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FA),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Redondo(icono: Icons.remove_rounded, lleno: false, onTap: onMenos),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 34),
            child: Text(valor, textAlign: TextAlign.center, style: Mock.fuerte),
          ),
          _Redondo(icono: Icons.add_rounded, lleno: true, onTap: onMas),
        ],
      ),
    );
  }
}

class _Redondo extends StatelessWidget {
  final IconData icono;
  final bool lleno;
  final VoidCallback? onTap;
  const _Redondo({required this.icono, required this.lleno, this.onTap});

  @override
  Widget build(BuildContext context) {
    final activo = onTap != null;
    return Material(
      color: lleno
          ? (activo ? Mock.azul : Mock.azul.withValues(alpha: 0.35))
          : Colors.white,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 28,
          height: 28,
          child: Icon(
            icono,
            size: 18,
            color: lleno
                ? Colors.white
                : (activo ? Mock.tinta : Mock.grisClaro),
          ),
        ),
      ),
    );
  }
}

/// Círculo con iniciales («AQ»).
class Iniciales extends StatelessWidget {
  final String nombre;
  final double tam;
  final Color color;
  const Iniciales(
    this.nombre, {
    super.key,
    this.tam = 40,
    this.color = colorDelTema,
  });

  static String de(String nombre) {
    final partes = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty);
    final letras = partes.take(2).map((p) => p[0].toUpperCase()).join();
    return letras.isEmpty ? '?' : letras;
  }

  @override
  Widget build(BuildContext context) {
    final color = this.color.delTema;
    return Container(
      width: tam,
      height: tam,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Text(
        de(nombre),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: tam * 0.36,
        ),
      ),
    );
  }
}

/// Cuadrito de ícono con fondo de color (tienda, caja, campana…).
class IconoCaja extends StatelessWidget {
  final IconData icono;
  final Color color;
  final double tam;
  final bool lleno;
  const IconoCaja(
    this.icono, {
    super.key,
    this.color = colorDelTema,
    this.tam = 40,
    this.lleno = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = this.color.delTema;
    return Container(
      width: tam,
      height: tam,
      decoration: BoxDecoration(
        color: lleno ? color : color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(tam * 0.28),
      ),
      child: Icon(icono, color: lleno ? Colors.white : color, size: tam * 0.52),
    );
  }
}

/// Buscador blanco redondeado con lupa.
class BuscadorMock extends StatelessWidget {
  final String pista;
  final ValueChanged<String>? onChanged;
  final TextEditingController? controller;
  const BuscadorMock({
    super.key,
    required this.pista,
    this.onChanged,
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: pista,
        hintStyle: const TextStyle(color: Mock.grisClaro),
        prefixIcon: const Icon(Icons.search_rounded, color: Mock.gris),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(99),
          borderSide: const BorderSide(color: Mock.borde),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(99),
          borderSide: const BorderSide(color: Mock.borde),
        ),
      ),
    );
  }
}

/// Título de sección con enlace opcional a la derecha («Ver todas»).
class SeccionMock extends StatelessWidget {
  final String titulo;
  final String? enlace;
  final VoidCallback? onEnlace;
  const SeccionMock(this.titulo, {super.key, this.enlace, this.onEnlace});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(titulo, style: Mock.seccion)),
        if (enlace != null)
          GestureDetector(
            onTap: onEnlace,
            child: Text(
              enlace!,
              style: TextStyle(
                color: Mock.azul,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
      ],
    );
  }
}

/// Barra de progreso por etapas (completar perfil, abrir lavandería, ruta).
class EtapasMock extends StatelessWidget {
  final int total;
  final int hechas;
  final Color color;
  const EtapasMock({
    super.key,
    required this.total,
    required this.hechas,
    this.color = colorDelTema,
  });

  @override
  Widget build(BuildContext context) {
    final color = this.color.delTema;
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: 5,
              decoration: BoxDecoration(
                color: i < hechas ? color : Mock.borde,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Barra inferior de los mockups: ícono + texto, el elegido con píldora celeste.
class NavMock extends StatelessWidget {
  final List<({IconData icono, String texto})> items;
  final int actual;
  final ValueChanged<int> onElegir;
  const NavMock({
    super.key,
    required this.items,
    required this.actual,
    required this.onElegir,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Mock.borde)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => onElegir(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: 58,
                          height: 32,
                          decoration: BoxDecoration(
                            color: i == actual
                                ? AppTheme.agua.withValues(alpha: 0.75)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Icon(
                            items[i].icono,
                            size: 22,
                            color: i == actual ? Mock.azul : Mock.gris,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          items[i].texto,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: i == actual
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: i == actual ? Mock.azul : Mock.gris,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Logo cuadrado azul con la gota.
class LogoGota extends StatelessWidget {
  final double tam;
  const LogoGota({super.key, this.tam = 72});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: tam,
      height: tam,
      decoration: BoxDecoration(
        color: Mock.azul,
        borderRadius: BorderRadius.circular(tam * 0.26),
      ),
      child: Icon(
        Icons.water_drop_outlined,
        color: Colors.white,
        size: tam * 0.5,
      ),
    );
  }
}

/// Campo con etiqueta arriba (gris) como en los formularios del mockup.
class CampoMock extends StatelessWidget {
  final String etiqueta;
  final Widget child;
  const CampoMock({super.key, required this.etiqueta, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(etiqueta, style: Mock.etiqueta),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

/// Recuadro de foto/documento: lleno con ✓ cuando ya está, punteado si falta.
class CasillaFoto extends StatelessWidget {
  final String texto;
  final bool lista;
  final IconData iconoVacio;
  final VoidCallback? onTap;
  final Widget? imagen;
  const CasillaFoto({
    super.key,
    required this.texto,
    required this.lista,
    this.iconoVacio = Icons.photo_camera_outlined,
    this.onTap,
    this.imagen,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: CustomPaint(
        painter: lista ? null : _Punteado(),
        child: Container(
          height: 70,
          decoration: BoxDecoration(
            color: lista ? Mock.azulSuave : Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (imagen != null && lista)
                Opacity(opacity: 0.35, child: imagen),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    lista ? Icons.check_rounded : iconoVacio,
                    color: Mock.azul,
                    size: 22,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    texto,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Mock.azul,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Punteado extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Mock.azul.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)),
      );
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Chips del mockup conectados al DefaultTabController de la pantalla.
class ChipsDeTabs extends StatelessWidget {
  final List<String> opciones;
  const ChipsDeTabs({super.key, required this.opciones});

  @override
  Widget build(BuildContext context) {
    final c = DefaultTabController.of(context);
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) => Align(
        alignment: Alignment.centerLeft,
        child: ChipsMock(
          opciones: opciones,
          elegido: c.index,
          onElegir: c.animateTo,
        ),
      ),
    );
  }
}
