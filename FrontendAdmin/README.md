# Domus Fuego · ERP (React)

Interfaz de administración del restaurante. Cubre las **54 tablas** de la base, organizadas en 8 módulos.
Desde la versión 2.0 está hecho con **React 19 + React Router 8**, y se compila con **Vite 8**.
La versión anterior (HTML, CSS y JavaScript sin framework) está guardada en `../_version-html/FrontendAdmin`.
La documentación completa de la migración está en `../docs/Migracion-React-Domus-Fuego.pdf`.

## Requisitos

- Node.js 20.19 o superior (probado con Node 24).
- En modo `api`: la API de la carpeta `../API` en marcha (ver `API/README.md`).

## Comandos

```powershell
npm install          # una sola vez
npm run dev          # http://127.0.0.1:5174 conectado a la API (http://localhost:3000/api)
npm run dev:demo     # http://127.0.0.1:5174 con datos de demostración en el navegador, sin API
npm run build        # compila a dist/ (modo api)
npm run build:demo   # compila a dist/ en modo demostración
npm run preview      # sirve dist/ en http://127.0.0.1:5174
```

En el modo demostración el ingreso muestra un botón por cada perfil (rol). Para volver a los datos de
ejemplo: menú del usuario → **Restablecer datos de demostración**.

## Rutas

El ERP usa `HashRouter`: la ruta va después del `#`, así que `dist/` funciona en cualquier carpeta de
cualquier hosting sin reglas de reescritura.

| Dirección | Pantalla |
|---|---|
| `#/ingresar` | Ingreso (con `?motivo=expirada` o `?motivo=salida` muestra el aviso correspondiente) |
| `#/crear-cuenta` | Crear cuenta (solo con la API; en modo demostración no aparece) |
| `#/` | Tablero |
| `#/ventas` | Módulo con sus secciones |
| `#/ventas/factura` | Listado (búsqueda, filtros, orden, paginación, CSV) |
| `#/ventas/factura/15` | Ficha del registro, con sus procesos, detalle e historial |

`public/login.html` redirige los marcadores antiguos a `#/ingresar`.

## Crear cuenta

En la pantalla de ingreso, **Crear cuenta** permite registrarse a quien ya es **empleado activo**.
La persona se identifica con su cédula y elige su usuario y su clave. La API (`POST /api/auth/registro`) decide qué pasa:

- **El empleado ya tiene usuario pero sin clave** (por ejemplo, `admin` recién instalado): se activa esa cuenta con la
  clave elegida y conserva sus roles. Así se pone la primera clave del administrador.
- **El empleado no tiene usuario:** se crea uno **sin roles**. Puede ingresar, pero no ve ningún módulo hasta que el
  administrador le asigne un rol en Seguridad → Usuarios.
- **El empleado ya tiene una cuenta con clave:** se rechaza. La clave la restablece el administrador.

Mientras `admin` no tenga clave, cualquiera que conozca la cédula de su empleado podría activarlo. Actívalo apenas
instales el sistema.

## Variables de entorno

| Variable | Para qué |
|---|---|
| `VITE_MODO` | `demo` usa los datos de ejemplo. Cualquier otro valor usa la API. `.env.demo` ya lo trae |
| `VITE_API_URL` | URL de la API. Por defecto es `http://localhost:3000/api` en tu PC y la de Render publicada |

Al publicar, agrega la URL del ERP a `CORS_ORIGENES` en la API.

## Publicación

Se publica en GitHub Pages junto con la web pública, en la subcarpeta `/erp/`
(`https://jjamesrxzn7.github.io/<repositorio>/erp/`), con el flujo `.github/workflows/pages.yml`.
La API se toma de la variable del repositorio `URL_API` o, si no existe, de
`https://domus-fuego-api.onrender.com/api`.

## Estructura

```
src/
  main.jsx            Rutas (HashRouter), proveedores de avisos y diálogos, error de ruta
  nucleo/             Lógica conservada de la versión HTML, ahora como módulos ES sobre el objeto DF:
                      config, utilidades, etiquetas, validación, esquema, servicio-api, servicio-demo
                      (el servicio se carga diferido: el de demostración solo se descarga en modo demo)
  contexto/           Sesion (useApp), Avisos (notificaciones), Dialogos (pila de diálogos con promesas)
  ganchos/            usePagina (título, migas y foco al título)
  logica/registros.js Funciones puras: rutas, permisos por fila, formatos de valores
  componentes/        Boton, Dialogo (<dialog> nativo), Icono, Valores, Ficha, FilaTabla,
                      MenuLateral, MenuUsuario
  formularios/        campos.js (lógica de campos), Campo.jsx, FormularioDialogo.jsx,
                      acciones.jsx (abrir/editar/borrar/procesos)
  especiales/         NuevaReserva, NuevoUsuario, AgregarProducto (catálogo), MatrizPermisos,
                      Diferencias (auditoría antes/después), CambiarClave
  paginas/            Login, Aplicacion (estructura), Tablero, Modulo, Lista, Registro, Avisos (404 y sin permiso)
  estilos/admin.css   Los mismos estilos de la versión HTML
public/               iconos.svg (sprite), fuentes, imágenes, login.html
```

## Módulos

El menú muestra las cabeceras y los catálogos (34 pantallas). Las 20 tablas de detalle no salen en el
menú: se manejan dentro de su cabecera, con su propia sección (la API sigue sirviendo las 54 tablas y
cada detalle conserva su ruta). Se definen en `DF.modulos` (`tablas` y `detalles`) de `src/nucleo/etiquetas.js`.

| Módulo | En el menú | Dentro de su cabecera |
|---|---|---|
| Ventas | Facturas, comandas, reservas, clientes | Productos y opciones elegidas (factura), productos a preparar (comanda) |
| Menú y recetas | Platos y bebidas, grupos de opciones, opciones | Receta y grupos de opciones (plato), insumos que consume (opción) |
| Inventario | Insumos, lotes, kárdex, ajustes, producción interna | Ingredientes de una tanda (solo sub-recetas), "Se usa en estos platos" y conversiones (insumo), lotes ajustados (ajuste) |
| Compras | Órdenes de compra, recepciones, proveedores | Insumos pedidos (orden), insumos a recibir (recepción), insumos que ofrece (proveedor) |
| Talento humano | Empleados, departamentos, cargos, roles de pago, bonificaciones, descuentos | Cargos y cargas familiares (empleado); nómina, bonificaciones y descuentos (rol de pago) |
| Contabilidad | Asientos, plan de cuentas, tipos de cuenta, centros de costo, bancos | Líneas del asiento |
| Seguridad | Usuarios, roles, permisos, auditoría | Roles (usuario), matriz de permisos (rol) |
| Configuración | Categorías, unidades de medida, ciudades, parámetros | — |

### Flujo de venta (como se atiende una mesa)

1. **Nueva cuenta** (Ventas → Facturas): solo la mesa o referencia, ej. "Mesa 4". Queda **Abierta**.
2. **Agregar producto**: los platos y bebidas que piden. Cada línea queda **Por enviar**.
3. **Enviar a cocina/barra**: manda solo lo que aún no se envió. Crea una comanda por área
   (cocina y/o barra) y descuenta el inventario. Las líneas pasan a **Enviado**.
4. Si piden más, se agrega y se vuelve a enviar: cada envío es una **ronda** con su propia comanda.
5. **Cobrar** al final: cliente (vacío = consumidor final) y forma de pago. La factura pasa a
   **Aprobada** y se crea el asiento contable.

Reglas: no se cobra con productos sin enviar; solo se quitan líneas que no se enviaron; una cuenta con
algo enviado no se anula (se cobra). Si algo no se sirvió, se **cancela su comanda**: esas líneas quedan
anuladas y la cuenta se recalcula (el inventario ya usado no vuelve). Los botones deshabilitados
muestran el motivo.

### Compras por proveedor

Cada proveedor tiene su lista de **insumos que ofrece** (en su ficha). En la orden de compra,
"Agregar insumo" solo muestra los insumos de ese proveedor, y la base rechaza cualquier otro.
La **unidad de compra** depende del insumo elegido: su unidad base y las que tienen conversión,
con la equivalencia a la vista (ej. tocino: Gramo, Kilogramo (1.000 gramos), Libra (453,59 gramos)).
Al registrar una conversión, el destino es siempre la unidad base y el origen no puede ser de otro
tipo (un insumo que se pesa no se convierte desde mililitros, ni un líquido desde kilos).
Estas listas dependientes se declaran en `OPCIONES_SEGUN` de `src/logica/registros.js`.

### Campos numéricos

Solo aceptan lo que la base admite: no entran letras, la coma se convierte en punto, no se pueden
escribir más decimales ni más cifras enteras de las que permite la columna, y el signo menos solo
entra donde se admiten negativos.
Las cantidades se adaptan a la unidad: en kilos, libras o litros llevan decimales (2.5 kg); en
unidades, cajas, botellas o paquetes solo enteros (3 cajas). La ayuda de cada campo lo dice en
palabras simples ("Cuánto vas a pedir, en cajas. Solo números enteros, ej. 3.") y nombra la unidad
también en el valor ("Lo que cobra el proveedor por cada caja"). Se declara en `AJUSTES_SEGUN`.
La base de datos aplica la misma regla (parche `14_reglas_cantidades_iva.sql`): no acepta 2.5 cajas
aunque alguien llame a la API directamente.

### IVA

La tarifa está en Configuración → Parámetros → `IVA_TARIFA` (hoy **0.15 = 15 %**). Se puede cambiar,
pero solo como proporción entre 0 y 1 (0.15, 0.12…): la base rechaza "15" o texto. El cambio se usa
en las ventas y compras que se calculen desde ese momento; lo ya aprobado conserva su IVA y el cambio
queda en la auditoría.

### Documentos aprobados

Órdenes de compra, recepciones, ajustes, producciones, facturas, pagos y asientos se corrigen solo
mientras están abiertos. Una vez aprobados, anulados o cerrados quedan como constancia: el ERP solo
los muestra (sin Editar ni Eliminar, ni en el encabezado ni en sus líneas), la API rechaza cambios en
sus líneas y la base de datos impide borrar el documento o cualquiera de sus líneas aunque alguien se
conecte directo (parche `15_documentos_cerrados.sql`).

### Recepciones

Al aprobar una orden de compra se crea su recepción. Bodega registra por cada insumo lo que llegó,
el lote del proveedor y la caducidad; si algo no llegó, lo registra con 0 y el motivo.
"Confirmar recepción" ingresa a bodega lo recibido y se activa solo cuando todos los insumos están
registrados (la base lo exige también, parche `16_recepcion_completa.sql`). Si la recepción tiene un
solo insumo, el botón se llama "Recibir y confirmar": abre el formulario de ese insumo y confirma al
guardar, sin un paso aparte. Si no llegó nada, la recepción se cancela.

### Lotes y caducidad

Cada ingreso a bodega es un lote (código automático LOT…). Las salidas siguen FEFO: primero el lote
que vence antes; los vencidos nunca se usan. Los insumos no perecederos (salsas embotelladas,
gaseosas, licores…) no llevan caducidad y salen al final. En Inventario → Lotes, el filtro
**"Vencidos por dar de baja"** muestra los lotes que ya pasaron su caducidad y siguen activos con
saldo: se dan de baja con un ajuste de inventario por caducidad, y el lote pasa a **Caducado**.
Un lote que se consume entero pasa a **Agotado**. Los lotes nunca se borran: quedan para el kárdex y
la trazabilidad.

## Calidad

- **Accesibilidad (WCAG 2.2 AA):** axe-core con 0 violaciones en ingreso, tablero, listados, fichas, auditoría,
  diálogos, formularios con errores, catálogo, vista móvil y menú lateral móvil. Diálogos nativos que atrapan
  el foco y lo devuelven, foco al título al cambiar de pantalla, anuncios para lectores de pantalla,
  estados con texto (no solo color).
- **Formularios:** se generan desde el esquema real de la base, son controlados por React y validan tipo,
  largo, obligatorios, CHECK, reglas entre campos, cédula/RUC, teléfonos, correos y fechas. Antes de descartar
  cambios piden confirmación.
- **Seguridad en la interfaz:** React escapa todo el texto (sin `dangerouslySetInnerHTML`). El CSV está
  protegido contra fórmulas, la sesión expira por inactividad y el frontend nunca usa `service_role`.
  La seguridad real la aplican la API (JWT, permisos por módulo) y PostgreSQL.

Íconos: [Lucide](https://lucide.dev) (licencia ISC). Fuentes: Inter y Alegreya (OFL).
