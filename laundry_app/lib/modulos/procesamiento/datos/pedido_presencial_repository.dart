import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/contrato/modelos/pedido.dart';
import '../../../core/sesion/auth_repository.dart';

/// Cliente encontrado en el mostrador (HU-20).
class ClienteEncontrado {
  final String uid;
  final String nombre;
  final String email;
  final String telefono;

  /// Carnet con el que se lo encontró (o el que trae su perfil).
  final String ci;

  /// Cómo se lo encontró: 'ci' (perfil), 'ci-pedido' (un pedido anterior en
  /// esta lavandería guardó su carnet), 'correo' o 'nuevo' (lo registró el
  /// empleado en el mostrador porque no tiene la app).
  final String via;

  const ClienteEncontrado({
    required this.uid,
    required this.nombre,
    required this.email,
    this.telefono = '',
    this.ci = '',
    required this.via,
  });

  /// Cliente que no tiene la app: el empleado lo registra en el mostrador
  /// solo con nombre, carnet y teléfono. No se le crea cuenta.
  factory ClienteEncontrado.sinCuenta({
    required String nombre,
    required String ci,
    String telefono = '',
  }) => ClienteEncontrado(
    uid: idClienteMostrador(ci),
    nombre: nombre.trim(),
    email: '',
    telefono: telefono.trim(),
    ci: normalizarCi(ci),
    via: 'nuevo',
  );

  /// true si no tiene cuenta en la app (registrado en el mostrador).
  bool get sinCuenta => esClienteMostrador(uid);
}

/// Prefijo del `clienteId` de un cliente sin cuenta: «mostrador:CI». Así sus
/// pedidos se agrupan por persona (historial, finanzas) y nunca chocan con el
/// uid de una cuenta real. Las reglas de Firestore exigen este mismo formato.
const kPrefijoClienteMostrador = 'mostrador:';

String idClienteMostrador(String ci) =>
    '$kPrefijoClienteMostrador${normalizarCi(ci)}';

bool esClienteMostrador(String clienteId) =>
    clienteId.startsWith(kPrefijoClienteMostrador);

/// Solo dígitos y letras del complemento (p. ej. «1234567-1A» → «12345671A»):
/// así «1234567 LP» y «1234567LP» son el mismo carnet.
String normalizarCi(String ci) =>
    ci.toUpperCase().replaceAll(RegExp(r'[^0-9A-Z]'), '');

bool pareceCorreo(String texto) => texto.contains('@');

final pedidoPresencialRepositoryProvider = Provider<PedidoPresencialRepository>(
  (ref) => PedidoPresencialRepository(
    ref.watch(firestoreProvider),
    ref.watch(firebaseAuthProvider),
  ),
);

class PedidoPresencialRepository {
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  PedidoPresencialRepository(this._db, this._auth);

  /// Busca al cliente por carnet o, si el texto tiene «@», por correo.
  ///
  /// El perfil del cliente (`usuarios`) no guarda hoy el carnet: solo lo
  /// piden las postulaciones (repartidor, empleado, dueño). Por eso el carnet
  /// se busca en dos lugares: el campo `ci` del perfil (si algún día el
  /// registro lo pide) y los pedidos presenciales anteriores de esta
  /// lavandería, que sí guardan `clienteCi`. La primera vez se lo encuentra
  /// por correo y desde ahí ya sale por carnet.
  Future<ClienteEncontrado?> buscar(String texto, String lavanderiaId) async {
    final t = texto.trim();
    if (t.isEmpty) return null;
    if (pareceCorreo(t)) return _porCorreo(t);
    final ci = normalizarCi(t);
    if (ci.isEmpty) return null;

    final perfil = await _db
        .collection('usuarios')
        .where('role', isEqualTo: 'cliente')
        .where('ci', isEqualTo: ci)
        .limit(1)
        .get();
    if (perfil.docs.isNotEmpty) {
      return _deUsuario(perfil.docs.first, via: 'ci', ci: ci);
    }

    final previo = await _db
        .collection('pedidos')
        .where('lavanderiaId', isEqualTo: lavanderiaId)
        .where('clienteCi', isEqualTo: ci)
        .limit(1)
        .get();
    if (previo.docs.isNotEmpty) {
      final d = previo.docs.first.data();
      return ClienteEncontrado(
        uid: d['clienteId'] as String? ?? '',
        nombre: d['clienteNombre'] as String? ?? '',
        email: d['clienteEmail'] as String? ?? '',
        telefono: d['clienteTelefono'] as String? ?? '',
        ci: ci,
        via: 'ci-pedido',
      );
    }
    return null;
  }

  Future<ClienteEncontrado?> _porCorreo(String correo) async {
    final variantes = {correo, correo.toLowerCase()}.toList();
    final q = await _db
        .collection('usuarios')
        .where('role', isEqualTo: 'cliente')
        .where('email', whereIn: variantes)
        .limit(1)
        .get();
    if (q.docs.isEmpty) return null;
    return _deUsuario(q.docs.first, via: 'correo');
  }

  ClienteEncontrado _deUsuario(
    QueryDocumentSnapshot<Map<String, dynamic>> doc, {
    required String via,
    String ci = '',
  }) {
    final d = doc.data();
    final nombre = (d['nombre'] as String? ?? '').trim();
    return ClienteEncontrado(
      uid: doc.id,
      nombre: nombre.isNotEmpty
          ? nombre
          : '${d['nombres'] ?? ''} ${d['apellidos'] ?? ''}'.trim(),
      email: d['email'] as String? ?? '',
      telefono: d['telefono'] as String? ?? '',
      ci: ci.isNotEmpty ? ci : normalizarCi(d['ci'] as String? ?? ''),
      via: via,
    );
  }

  /// Crea el pedido a nombre del cliente, ya con la ropa en el mostrador.
  /// Las prendas y el precio se fijan después en «Registrar prendas».
  Future<Pedido> crear({
    required ClienteEncontrado cliente,
    required String ciIngresado,
    required String lavanderiaId,
    required String lavanderiaNombre,
    required String empleadoNombre,
    String notas = '',
  }) async {
    final uid = _auth.currentUser!.uid;
    final ci = normalizarCi(ciIngresado).isNotEmpty
        ? normalizarCi(ciIngresado)
        : cliente.ci;
    // Sin cuenta: su id sale del carnet (si se corrigió el carnet, también
    // cambia el id), y el carnet y el nombre son obligatorios.
    if (cliente.sinCuenta && (ci.isEmpty || cliente.nombre.trim().isEmpty)) {
      throw ArgumentError('Falta el nombre o el carnet del cliente');
    }
    final clienteId = cliente.sinCuenta ? idClienteMostrador(ci) : cliente.uid;
    final ref = await _db.collection('pedidos').add({
      'clienteId': clienteId,
      'clienteNombre': cliente.nombre,
      'clienteEmail': cliente.email,
      if (ci.isNotEmpty) 'clienteCi': ci,
      if (cliente.telefono.isNotEmpty) 'clienteTelefono': cliente.telefono,
      'lavanderiaId': lavanderiaId,
      'lavanderiaNombre': lavanderiaNombre,
      'prendas': <String, int>{},
      'notas': notas,
      'estado': EstadoPedido.recibido.name,
      'creadoEn': FieldValue.serverTimestamp(),
      'tipoEntrega': TipoEntrega.clienteLleva.name,
      'direccionRecojo': '',
      'recojoLat': null,
      'recojoLng': null,
      'costoPrendas': 0,
      'costoEnvio': 0,
      'modoRopaRegular': ModoCobroRegular.pieza.name,
      'cantidadRopaRegular': 0,
      'repartidorUid': null,
      'entregaCompletada': false,
      'calificacionLavanderia': null,
      'precioConfirmado': false,
      'presencial': true,
      'registradoPor': uid,
      'ropaRecibidaEn': FieldValue.serverTimestamp(),
      'ropaRecibidaPor': uid,
      'historialEstados': [
        CambioEstado.nuevo(
          EstadoPedido.recibido,
          porUid: uid,
          porNombre: empleadoNombre,
        ),
      ],
    });
    final doc = await ref.get();
    return Pedido.fromMap(doc.id, doc.data() ?? const {});
  }
}
