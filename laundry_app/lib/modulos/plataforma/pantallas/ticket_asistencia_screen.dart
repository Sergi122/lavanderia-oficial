import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/widgets/ui_mock.dart';
import '../../../core/widgets/soporte_dialogo.dart';

import 'package:image_picker/image_picker.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sesion/auth_repository.dart';
import '../../../core/contrato/datos/soporte_repository.dart';
import '../../../core/contrato/modelos/pedido.dart';
import '../../../core/contrato/datos/pedido_repository.dart';
import '../../../core/marcos/navegacion_cliente.dart';
import '../../../core/contrato/modelos/app_user.dart';

const _categorias = [
  (Icons.checkroom_outlined, 'Prenda dañada o perdida'),
  (Icons.schedule_outlined, 'Demora en mi pedido'),
  (Icons.two_wheeler_outlined, 'Problema con el repartidor'),
  (Icons.payments_outlined, 'Cobro incorrecto'),
  (Icons.phone_android_outlined, 'Falla de la app'),
  (Icons.help_outline, 'Otro'),
];

/// "Si pasa algo": el cliente abre un ticket (opcionalmente ligado a un
/// pedido) y ve la respuesta del equipo cuando lo resuelven.
class TicketAsistenciaScreen extends ConsumerStatefulWidget {
  const TicketAsistenciaScreen({super.key});

  @override
  ConsumerState<TicketAsistenciaScreen> createState() =>
      _TicketAsistenciaScreenState();
}

class _TicketAsistenciaScreenState
    extends ConsumerState<TicketAsistenciaScreen> {
  final _mensajeCtrl = TextEditingController();
  String? _categoria;
  Pedido? _pedido;
  String _foto = '';
  bool _enviando = false;

  @override
  void dispose() {
    _mensajeCtrl.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    final u = ref.read(currentAppUserProvider).valueOrNull;
    if (u == null) return;
    if (_categoria == null) {
      _aviso('Elige qué pasó');
      return;
    }
    if (_mensajeCtrl.text.trim().length < 10) {
      _aviso('Cuéntanos un poco más (mínimo 10 letras)');
      return;
    }
    setState(() => _enviando = true);
    try {
      await ref
          .read(soporteRepositoryProvider)
          .crearTicket(
            autorUid: u.uid,
            autorNombre: u.nombre,
            lavanderiaId: _pedido?.lavanderiaId ?? '',
            lavanderiaNombre: _pedido?.lavanderiaNombre ?? '',
            asunto: _categoria!,
            mensaje: _mensajeCtrl.text.trim(),
            rolAutor: u.role.name,
            categoria: _categoria!,
            pedidoId: _pedido?.id,
            fotoBase64: _foto,
          );
      if (!mounted) return;
      setState(() {
        _categoria = null;
        _pedido = null;
        _foto = '';
        _mensajeCtrl.clear();
      });
      _aviso('Ticket enviado. Te responderemos aquí mismo.');
    } catch (e) {
      _aviso('No se pudo enviar: $e');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _adjuntarFoto() async {
    final foto = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1000,
      imageQuality: 60,
    );
    if (foto == null) return;
    final bytes = await foto.readAsBytes();
    setState(() => _foto = base64Encode(bytes));
  }

  void _aviso(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  @override
  Widget build(BuildContext context) {
    final pedidos = ref.watch(misPedidosProvider).valueOrNull ?? const [];
    final tickets = ref.watch(misTicketsProvider);

    final esClienteNav =
        ref.watch(currentAppUserProvider).valueOrNull?.role == UserRole.cliente;
    return Scaffold(
      bottomNavigationBar: esClienteNav
          ? const NavegacionCliente(actual: 2)
          : null,
      appBar: const BarraMock(titulo: 'Ticket de asistencia'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          const Text(
            '¿Pasó algo? Cuéntanos y te respondemos en menos de 24 h.',
            style: TextStyle(color: Mock.gris, fontSize: 14, height: 1.4),
          ),
          if (pedidos.isNotEmpty) ...[
            const SizedBox(height: 14),
            CampoMock(
              etiqueta: 'Pedido relacionado',
              child: DropdownButtonFormField<String?>(
                initialValue: _pedido?.id,
                isExpanded: true,
                icon: const Icon(Icons.chevron_right_rounded),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.inventory_2_outlined),
                ),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Ninguno')),
                  for (final p in pedidos.take(15))
                    DropdownMenuItem(
                      value: p.id,
                      child: Text(
                        '${codigoDePedido(p.id)} · ${p.lavanderiaNombre}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (id) => setState(
                  () => _pedido = id == null
                      ? null
                      : pedidos.firstWhere((p) => p.id == id),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          const Text('Motivo', style: Mock.etiqueta),
          const SizedBox(height: 8),
          ChipsMock(
            desplazable: false,
            opciones: [for (final c in _categorias) c.$2],
            elegido: _categorias.indexWhere((c) => c.$2 == _categoria),
            onElegir: (i) => setState(() => _categoria = _categorias[i].$2),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _mensajeCtrl,
            maxLines: 4,
            maxLength: 600,
            decoration: const InputDecoration(
              hintText: 'Cuéntanos qué pasó: prendas, fechas, lo que nos ayude',
            ),
          ),
          if (_foto.isNotEmpty) ...[
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    base64Decode(_foto),
                    width: 56,
                    height: 56,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(child: Text('Foto adjunta', style: Mock.sub)),
                IconButton(
                  tooltip: 'Quitar foto',
                  onPressed: () => setState(() => _foto = ''),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _adjuntarFoto,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(_foto.isEmpty ? 'Adjuntar foto' : 'Cambiar foto'),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Mock.azul),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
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
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const Text('Mis tickets', style: Mock.seccion),
          const SizedBox(height: 10),
          tickets.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('No se pudieron cargar: $e'),
            data: (lista) => lista.isEmpty
                ? const Text('Aún no abriste ningún ticket.', style: Mock.sub)
                : Column(
                    children: [for (final t in lista) TicketCard(ticket: t)],
                  ),
          ),
        ],
      ),
    );
  }
}
