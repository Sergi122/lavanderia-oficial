import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../contrato/datos/soporte_repository.dart';
import '../contrato/modelos/ticket_soporte.dart';
import '../sesion/auth_repository.dart';
import 'ui_mock.dart';

/// Tickets que ya respondió soporte y que el usuario vio en esta sesión
/// (para el puntito del botón «Soporte»).
final ticketsRespuestaVistosProvider = StateProvider<Set<String>>((_) => {});

/// Respuestas del soporte que el usuario todavía no abrió.
final respuestasSinVerProvider = Provider<int>((ref) {
  final vistos = ref.watch(ticketsRespuestaVistosProvider);
  final lista = ref.watch(misTicketsProvider).valueOrNull ?? const [];
  return lista
      .where(
        (t) =>
            t.estado == EstadoTicket.resuelto &&
            t.respuesta.isNotEmpty &&
            !vistos.contains(t.id),
      )
      .length;
});

/// Ventana de soporte del admin: escribir un ticket nuevo y ver los propios
/// con la respuesta del equipo (antes el admin no tenía dónde verla).
Future<void> abrirSoporte(
  BuildContext context, {
  required String lavanderiaId,
  required String lavanderiaNombre,
  String titulo = 'Soporte',
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _SoporteDialogo(
      lavanderiaId: lavanderiaId,
      lavanderiaNombre: lavanderiaNombre,
      titulo: titulo,
    ),
  );
}

/// Escucha los tickets del usuario y avisa con un SnackBar cuando soporte
/// responde uno mientras la app está abierta.
void escucharRespuestasSoporte(
  WidgetRef ref,
  BuildContext Function() contexto, {
  VoidCallback? alVer,
}) {
  ref.listen<AsyncValue<List<TicketSoporte>>>(misTicketsProvider, (antes, ahora) {
    final previos = {
      for (final t in antes?.valueOrNull ?? const <TicketSoporte>[]) t.id: t,
    };
    if (previos.isEmpty) return; // primera carga: no avisar de lo viejo
    for (final t in ahora.valueOrNull ?? const <TicketSoporte>[]) {
      final p = previos[t.id];
      if (p != null &&
          p.estado == EstadoTicket.abierto &&
          t.estado == EstadoTicket.resuelto) {
        final ctx = contexto();
        if (!ctx.mounted) return;
        ScaffoldMessenger.of(ctx).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 8),
            content: Text('Soporte respondió tu ticket «${t.asunto}»'),
            action: alVer == null
                ? null
                : SnackBarAction(label: 'Ver', onPressed: alVer),
          ),
        );
      }
    }
  });
}

class _SoporteDialogo extends ConsumerStatefulWidget {
  final String lavanderiaId;
  final String lavanderiaNombre;
  final String titulo;
  const _SoporteDialogo({
    required this.lavanderiaId,
    required this.lavanderiaNombre,
    required this.titulo,
  });

  @override
  ConsumerState<_SoporteDialogo> createState() => _SoporteDialogoState();
}

class _SoporteDialogoState extends ConsumerState<_SoporteDialogo> {
  final _asunto = TextEditingController();
  final _mensaje = TextEditingController();
  bool _enviando = false;
  String _aviso = '';

  @override
  void dispose() {
    _asunto.dispose();
    _mensaje.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_asunto.text.trim().isEmpty || _mensaje.text.trim().isEmpty) {
      setState(() => _aviso = 'Escribe el asunto y el mensaje.');
      return;
    }
    setState(() {
      _enviando = true;
      _aviso = '';
    });
    try {
      final u = ref.read(currentAppUserProvider).valueOrNull;
      await ref
          .read(soporteRepositoryProvider)
          .crearTicket(
            autorUid: u?.uid ?? ref.read(firebaseAuthProvider).currentUser!.uid,
            autorNombre: u?.nombre ?? '',
            lavanderiaId: widget.lavanderiaId,
            lavanderiaNombre: widget.lavanderiaNombre,
            asunto: _asunto.text.trim(),
            mensaje: _mensaje.text.trim(),
          );
      _asunto.clear();
      _mensaje.clear();
      setState(() => _aviso = 'Ticket enviado. La respuesta aparecerá abajo.');
    } catch (e) {
      setState(() => _aviso = 'No se pudo enviar: $e');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tickets = ref.watch(misTicketsProvider);
    // al abrir la ventana, las respuestas quedan vistas
    final respondidos = (tickets.valueOrNull ?? const <TicketSoporte>[])
        .where((t) => t.respuesta.isNotEmpty)
        .map((t) => t.id)
        .toSet();
    final vistos = ref.read(ticketsRespuestaVistosProvider);
    if (!vistos.containsAll(respondidos)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(ticketsRespuestaVistosProvider.notifier).state = {
          ...vistos,
          ...respondidos,
        };
      });
    }
    final alto = MediaQuery.sizeOf(context).height;
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 720, maxHeight: alto * 0.9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 12, 4),
              child: Row(
                children: [
                  Icon(Icons.support_agent_outlined, color: Mock.azul),
                  const SizedBox(width: 10),
                  Expanded(child: Text(widget.titulo, style: Mock.titulo)),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                children: [
                  Text('Nuevo ticket', style: Mock.seccion),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _asunto,
                    maxLength: 120,
                    decoration: const InputDecoration(labelText: 'Asunto'),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _mensaje,
                    minLines: 6,
                    maxLines: 14,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      labelText: 'Cuéntanos qué pasó',
                      alignLabelWithHint: true,
                    ),
                  ),
                  if (_aviso.isNotEmpty) ...[
                    Text(_aviso, style: Mock.sub.copyWith(fontSize: 13)),
                    const SizedBox(height: 8),
                  ],
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: _enviando ? null : _enviar,
                      icon: _enviando
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send_outlined),
                      label: const Text('Enviar ticket'),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text('Mis tickets y respuestas', style: Mock.seccion),
                  const SizedBox(height: 10),
                  tickets.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (e, _) => Text('No se pudieron cargar: $e'),
                    data: (lista) => lista.isEmpty
                        ? Text(
                            'Aún no abriste ningún ticket.',
                            style: Mock.sub,
                          )
                        : Column(
                            children: [
                              for (final t in lista) TicketCard(ticket: t),
                            ],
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

/// Tarjeta de un ticket propio con la respuesta del equipo de soporte.
class TicketCard extends StatelessWidget {
  final TicketSoporte ticket;
  const TicketCard({super.key, required this.ticket});

  @override
  Widget build(BuildContext context) {
    final abierto = ticket.estado == EstadoTicket.abierto;
    final f = ticket.creadoEn;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TarjetaMock(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${ticket.asunto}${f == null ? '' : ' · ${f.day}/${f.month}'}',
                    style: Mock.fuerte.copyWith(fontSize: 16),
                  ),
                ),
                PildoraEstado(
                  abierto ? 'Abierto' : 'Respondido',
                  color: abierto ? Mock.naranja : Mock.exito,
                ),
              ],
            ),
            if (ticket.mensaje.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(ticket.mensaje, style: Mock.sub.copyWith(fontSize: 13)),
            ],
            if (ticket.respuesta.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Mock.azulSuave,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 18,
                      color: Mock.azul,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Respuesta de soporte',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Mock.azul,
                            ),
                          ),
                          const SizedBox(height: 2),
                          SelectableText(
                            ticket.respuesta,
                            style: TextStyle(
                              fontSize: 14,
                              color: Mock.tinta,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (abierto) ...[
              const SizedBox(height: 8),
              Text(
                'Esperando respuesta del equipo de soporte.',
                style: Mock.sub,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
