# Módulos de la app (división v3, 04-nov)

Cada carpeta es **un módulo = un Sprint = una función grande** del sistema. Cada módulo
tiene sus propias pantallas y sus propios datos, y se puede programar y probar sin
esperar a los demás.

| Sprint | Carpeta | Módulo | Responsable | RF |
|---|---|---|---|---|
| S1 | `cuentas/` | Gestión de cuentas de usuario | Luis Dorado | RF-01 a RF-06 |
| S2 | `localizacion/` | Localización de lavanderías | Sergio Poma | RF-07 a RF-11 |
| S3 | `lavanderia/` | Configuración y monitoreo de la lavandería | Paulo Ferrufino | RF-12 a RF-16 |
| S4 | `personal/` | Gestión de personal y empleo | Milen Aliaga | RF-17 a RF-22 |
| S5 | `finanzas/` | Control de finanzas | Emanuel Velasco | RF-23 a RF-28 |
| S6 | `pedidos_cliente/` | Gestión de pedidos del cliente | Sergio Poma | RF-29 a RF-34 |
| S7 | `reparto/` | Gestión de reparto a domicilio | Paulo Ferrufino | RF-35 a RF-41 |
| S8 | `afiliacion/` | Afiliación de lavanderías y repartidores | Luis Dorado | RF-42 a RF-47 |
| S9 | `plataforma/` | Administración de la plataforma | Emanuel Velasco | RF-48 a RF-53 |
| S10 | `procesamiento/` | Procesamiento de pedidos en la lavandería | Milen Aliaga | RF-54 a RF-58 |

Dentro de cada módulo: `pantallas/` (lo que ve el usuario), `datos/` (lectura y
escritura en Firebase) y, si hace falta, `widgets/`.

## Lo común: `lib/core/`

- `sesion/`: inicio de sesión y usuario actual.
- `router/` (arma las rutas de los módulos activos, no importa ningún módulo), `arranque/` (qué es un módulo, menú del módulo) y `routing/rutas_modulos.dart` (**puertas entre módulos**).
- `contrato/`: modelos (Pedido, Lavanderia, AppUser…) y lecturas que usan varios módulos.
  Es el acuerdo de datos: colecciones, campos y estados del pedido.
- `theme/`, `widgets/`, `marcos/`: colores, componentes y barra de navegación.
- `escena_3d/`, `ia/`, `verificacion/`, `ubicacion/`, `notifications/`, `legal/`: servicios comunes.

## Correr solo tu módulo

Cada módulo tiene su propio arranque `lib/main_<carpeta>.dart` y sus rutas en
`lib/modulos/<carpeta>/modulo_<carpeta>.dart`.

```
flutter run -d chrome -t lib/main_finanzas.dart     # solo S5 Finanzas
CORRER_MODULO.bat finanzas                          # lo mismo en Windows
./correr_modulo.sh finanzas                         # lo mismo en Linux
flutter run -d chrome                               # la app completa (lib/main.dart)
```

- Siempre entra también **S1 Cuentas**, porque sin inicio de sesión no se puede probar nada.
- Abajo a la derecha sale una cinta con el nombre del módulo; al tocarla abre el
  **menú del módulo** con sus pantallas según el rol de la cuenta (admin, empleado…).
- Si una pantalla intenta abrir algo de otro módulo, sale «Esta pantalla es de otro
  módulo»: no se cae.
- El paquete solo lleva el código de ese módulo (lo demás ni se compila).

## Reglas

1. Un módulo **solo importa su propia carpeta y `lib/core/`**. Nunca otro módulo.
2. Para abrir una pantalla de otro módulo se usa su puerta en
   `core/routing/rutas_modulos.dart` (por ejemplo `abrirRegistrarPrendas(context, pedido: p)`).
3. Si algo lo necesitan dos módulos, va a `core/` y se acuerda en el Sprint Planning.
4. La prueba `test/arquitectura/modulos_independientes_test.dart` falla si se rompe la regla 1.
