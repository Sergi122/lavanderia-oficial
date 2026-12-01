import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/contrato/datos/pedido_repository.dart';
import '../../../core/contrato/modelos/pedido.dart';

/// El pedido ya se entregó y el cliente todavía no lo calificó.
bool puedeCalificar(Pedido p) =>
    p.estado == EstadoPedido.entregado && p.calificacionLavanderia == null;

/// Pedido todavía en camino o en la lavandería.
bool pedidoEnCurso(Pedido p) =>
    p.estado != EstadoPedido.entregado && !p.entregaCompletada;

/// Diálogo de estrellas + comentario; guarda la calificación de la lavandería
/// (y del repartidor, si hubo).
Future<void> calificarPedido(
  BuildContext context,
  WidgetRef ref,
  Pedido pedido,
) async {
  var estrellas = 5;
  final comentarioCtrl = TextEditingController();
  final confirmado = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Califica tu pedido'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    onPressed: () => setState(() => estrellas = i),
                    icon: Icon(
                      i <= estrellas ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                    ),
                  ),
              ],
            ),
            TextField(
              controller: comentarioCtrl,
              decoration: const InputDecoration(
                labelText: 'Comentario (opcional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Enviar'),
          ),
        ],
      ),
    ),
  );
  if (confirmado != true) return;
  await ref
      .read(pedidoRepositoryProvider)
      .calificar(
        pedido.id,
        lavanderiaId: pedido.lavanderiaId,
        calificacionLavanderia: estrellas,
        calificacionRepartidor: pedido.repartidorUid != null ? estrellas : null,
        comentario: comentarioCtrl.text.trim(),
      );
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('¡Gracias por calificar!')));
  }
}
