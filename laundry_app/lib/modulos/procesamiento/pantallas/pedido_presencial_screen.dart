import 'package:flutter/material.dart';

import '../../../core/widgets/ui_mock.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/contrato/datos/lavanderia_repository.dart';
import '../../../core/sesion/auth_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../datos/pedido_presencial_repository.dart';
import 'registrar_prendas_screen.dart';

/// HU-20: el cliente llega al local con su ropa. El empleado lo busca por su
/// carnet (o por su correo), crea el pedido a su nombre y pasa directo a
/// registrar las prendas con la IA.
class PedidoPresencialScreen extends ConsumerStatefulWidget {
  const PedidoPresencialScreen({super.key});

  @override
  ConsumerState<PedidoPresencialScreen> createState() =>
      _PedidoPresencialScreenState();
}

class _PedidoPresencialScreenState
    extends ConsumerState<PedidoPresencialScreen> {
  final _buscarCtrl = TextEditingController();
  final _ciCtrl = TextEditingController();
  final _notasCtrl = TextEditingController();
  final _nuevoNombreCtrl = TextEditingController();
  final _nuevoCiCtrl = TextEditingController();
  final _nuevoTelCtrl = TextEditingController();
  bool _registrandoNuevo = false;
  String? _errorNuevo;
  bool _buscando = false;
  bool _creando = false;
  bool _buscado = false;
  String? _error;
  ClienteEncontrado? _cliente;

  @override
  void dispose() {
    _buscarCtrl.dispose();
    _ciCtrl.dispose();
    _notasCtrl.dispose();
    _nuevoNombreCtrl.dispose();
    _nuevoCiCtrl.dispose();
    _nuevoTelCtrl.dispose();
    super.dispose();
  }

  Future<void> _buscar(String lavanderiaId) async {
    final texto = _buscarCtrl.text.trim();
    if (texto.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _buscando = true;
      _error = null;
      _cliente = null;
      _registrandoNuevo = false;
    });
    try {
      final c = await ref
          .read(pedidoPresencialRepositoryProvider)
          .buscar(texto, lavanderiaId);
      setState(() {
        _cliente = c;
        _buscado = true;
        if (c != null) _ciCtrl.text = c.ci;
      });
    } catch (e) {
      setState(() => _error = 'No se pudo buscar: $e');
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  /// Abre el formulario de cliente nuevo; si se buscó por carnet, lo
  /// deja ya escrito.
  void _abrirRegistro() {
    final t = _buscarCtrl.text.trim();
    setState(() {
      _registrandoNuevo = true;
      _errorNuevo = null;
      if (!pareceCorreo(t) && _nuevoCiCtrl.text.isEmpty) _nuevoCiCtrl.text = t;
    });
  }

  void _guardarNuevo() {
    final nombre = _nuevoNombreCtrl.text.trim();
    final ci = normalizarCi(_nuevoCiCtrl.text);
    final tel = _nuevoTelCtrl.text.trim();
    String? error;
    if (nombre.length < 3) {
      error = 'Escribe el nombre y apellido del cliente.';
    } else if (!RegExp(r'^[0-9]{5,10}[A-Z0-9]{0,4}$').hasMatch(ci)) {
      error =
          'Revisa el carnet: números y, si tiene, complemento o '
          'extensión (ej. 1234567 LP).';
    } else if (tel.isNotEmpty && !RegExp(r'^\+?[0-9 ]{7,15}$').hasMatch(tel)) {
      error = 'Revisa el teléfono (solo números).';
    }
    if (error != null) {
      setState(() => _errorNuevo = error);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _cliente = ClienteEncontrado.sinCuenta(
        nombre: nombre,
        ci: ci,
        telefono: tel,
      );
      _ciCtrl.text = ci;
      _registrandoNuevo = false;
      _errorNuevo = null;
    });
  }

  Future<void> _crear(String lavanderiaId) async {
    final c = _cliente;
    if (c == null) return;
    setState(() {
      _creando = true;
      _error = null;
    });
    try {
      final yo = ref.read(currentAppUserProvider).valueOrNull;
      final lav = ref.read(lavanderiaPorIdProvider(lavanderiaId)).valueOrNull;
      final pedido = await ref
          .read(pedidoPresencialRepositoryProvider)
          .crear(
            cliente: c,
            ciIngresado: _ciCtrl.text,
            lavanderiaId: lavanderiaId,
            lavanderiaNombre: lav?.nombre ?? '',
            empleadoNombre: yo == null
                ? ''
                : '${yo.nombre.trim().isEmpty ? '${yo.nombres} ${yo.apellidos}'.trim() : yo.nombre.trim()} (${yo.role.name})',
            notas: _notasCtrl.text.trim(),
          );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) =>
              RegistrarPrendasScreen(pedido: pedido, lavanderia: lav),
        ),
      );
    } catch (e) {
      setState(() => _error = 'No se pudo crear el pedido: $e');
    } finally {
      if (mounted) setState(() => _creando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lavanderiaId = ref
        .watch(currentAppUserProvider)
        .valueOrNull
        ?.lavanderiaId;
    final c = _cliente;
    return Scaffold(
      backgroundColor: AppTheme.fondo,
      appBar: const BarraMock(titulo: 'Pedido en el mostrador'),
      body: lavanderiaId == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Necesitas trabajar en una lavandería para registrar pedidos.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                _Tarjeta(
                  titulo: 'Buscar al cliente',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Escribe su número de carnet (CI). Si es la primera vez '
                        'que viene, búscalo por el correo de su cuenta.',
                        style: TextStyle(color: Colors.black54, fontSize: 13),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        key: const Key('presencial-buscar'),
                        controller: _buscarCtrl,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _buscar(lavanderiaId),
                        decoration: const InputDecoration(
                          labelText: 'Carnet (CI) o correo',
                          hintText: 'Ej. 1234567 LP o cliente@correo.com',
                          prefixIcon: Icon(Icons.badge_outlined),
                        ),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: _buscando
                            ? null
                            : () => _buscar(lavanderiaId),
                        icon: const Icon(Icons.search),
                        label: Text(_buscando ? 'Buscando…' : 'Buscar'),
                      ),
                      if (_buscando)
                        const Padding(
                          padding: EdgeInsets.only(top: 10),
                          child: LinearProgressIndicator(),
                        ),
                    ],
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                if (_buscado && c == null && !_buscando) ...[
                  const SizedBox(height: 12),
                  _Tarjeta(
                    titulo: 'No se encontró',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          pareceCorreo(_buscarCtrl.text)
                              ? 'No hay una cuenta de cliente con ese correo.'
                              : 'Ese carnet todavía no está asociado a ningún '
                                    'cliente de esta lavandería. Si tiene la app, '
                                    'búscalo por su correo.',
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Si no tiene la app, regístralo aquí con su nombre y '
                          'carnet. La próxima vez sale directo por su carnet.',
                          style: TextStyle(color: Colors.black54, fontSize: 13),
                        ),
                        if (!_registrandoNuevo) ...[
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            key: const Key('presencial-registrar-nuevo'),
                            onPressed: _abrirRegistro,
                            icon: const Icon(Icons.person_add_alt_1_outlined),
                            label: const Text('Registrar cliente nuevo'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                if (_registrandoNuevo && c == null) ...[
                  const SizedBox(height: 12),
                  _Tarjeta(
                    titulo: 'Cliente nuevo (sin la app)',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          key: const Key('presencial-nuevo-nombre'),
                          controller: _nuevoNombreCtrl,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Nombre y apellido',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          key: const Key('presencial-nuevo-ci'),
                          controller: _nuevoCiCtrl,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            labelText: 'Carnet (CI)',
                            hintText: 'Ej. 1234567 LP',
                            prefixIcon: Icon(Icons.badge_outlined),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          key: const Key('presencial-nuevo-tel'),
                          controller: _nuevoTelCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Celular (opcional)',
                            helperText:
                                'Para avisarle cuando su ropa esté lista',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                        ),
                        if (_errorNuevo != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              _errorNuevo!,
                              style: const TextStyle(color: Colors.red),
                            ),
                          ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            TextButton(
                              onPressed: () =>
                                  setState(() => _registrandoNuevo = false),
                              child: const Text('Cancelar'),
                            ),
                            const Spacer(),
                            FilledButton.icon(
                              key: const Key('presencial-nuevo-guardar'),
                              onPressed: _guardarNuevo,
                              icon: const Icon(Icons.check),
                              label: const Text('Continuar'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                if (c != null) ...[
                  const SizedBox(height: 12),
                  _Tarjeta(
                    titulo: c.sinCuenta
                        ? 'Cliente nuevo'
                        : 'Cliente encontrado',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: AppTheme.primary.withValues(
                              alpha: 0.12,
                            ),
                            child: Icon(
                              Icons.person_outline,
                              color: AppTheme.primary,
                            ),
                          ),
                          title: Text(
                            c.nombre.isEmpty ? 'Cliente sin nombre' : c.nombre,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            [
                              if (c.email.isNotEmpty) c.email,
                              if (c.telefono.isNotEmpty) c.telefono,
                              switch (c.via) {
                                'ci' => 'por carnet',
                                'ci-pedido' when c.sinCuenta =>
                                  'por carnet · sin la app',
                                'ci-pedido' => 'por carnet (pedido anterior)',
                                'nuevo' => 'registrado ahora · sin la app',
                                _ => 'por correo',
                              },
                            ].join(' · '),
                          ),
                        ),
                        TextField(
                          key: const Key('presencial-ci'),
                          controller: _ciCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Carnet (CI) del cliente',
                            helperText: 'Se guarda en el pedido para encontrarlo por carnet la próxima vez',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _notasCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Notas (opcional)',
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          key: const Key('presencial-crear'),
                          onPressed: _creando
                              ? null
                              : () => _crear(lavanderiaId),
                          icon: const Icon(Icons.document_scanner_outlined),
                          label: Text(
                            _creando
                                ? 'Creando…'
                                : 'Crear pedido y registrar prendas',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _Tarjeta extends StatelessWidget {
  final String titulo;
  final Widget child;
  const _Tarjeta({required this.titulo, required this.child});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.black12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );
}
