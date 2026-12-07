# Domus Fuego · ERP (React)

Interfaz de administración del restaurante. Cubre las **53 tablas** de la base, organizadas en 8 módulos.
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

| Módulo | Secciones |
|---|---|
| Ventas | Facturas, detalle, modificadores vendidos, comandas, reservas, clientes |
| Menú y recetas | Platos y bebidas, recetas, grupos de opciones, opciones, insumos por opción |
| Inventario | Insumos, lotes, kárdex, ajustes, producción interna, sub-recetas, conversiones |
| Compras | Órdenes de compra, recepciones, proveedores |
| Talento humano | Empleados, departamentos, cargos, cargas, roles de pago, bonificaciones, descuentos |
| Contabilidad | Asientos, plan de cuentas, tipos de cuenta, centros de costo, bancos |
| Seguridad | Usuarios, roles, permisos (matriz por rol), auditoría |
| Configuración | Categorías, unidades de medida, ciudades, parámetros |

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
