# Domus Fuego · API REST (N-capas + ORM)

API del ERP del restaurante. **Node.js + Express 5 + Prisma 7 (ORM) + PostgreSQL (Supabase)**.
Cubre las **54 tablas** de la base: 54 modelos, 54 repositorios, 54 controladores y 54 routers.

## Arquitectura

```text
API/
├── prisma/schema.prisma      # ORM: 54 modelos Prisma con sus relaciones (llaves foráneas reales)
├── src/
│   ├── config/index.js       # .env → configuración única (puerto, BD, JWT, CORS, HTTPS, paginación)
│   ├── models/               # Datos
│   │   ├── database.js       #   SINGLETON: una sola instancia de PrismaClient = un solo pool de conexiones
│   │   ├── Modelo.js         #   clase base de las interfaces de datos
│   │   └── <tabla>.model.js  #   ×54: columnas, tipos, CHECK, permisos, procesos
│   ├── repositories/         # REPOSITORY: única capa que toca la BD
│   │   ├── BaseRepository.js #   CRUD con el ORM + procedimientos sp_* con parámetros
│   │   ├── auth.repository.js
│   │   └── <tabla>.repository.js  ×54 (Singleton cada uno)
│   ├── controllers/          # MVC (la "C"): JSON estándar y códigos HTTP, sin SQL
│   │   ├── BaseController.js
│   │   ├── auth.controller.js
│   │   └── <tabla>.controller.js  ×54
│   ├── middlewares/          # CHAIN OF RESPONSIBILITY (ver middlewares/index.js)
│   ├── routes/               # index.js + auth.routes.js + <tabla>.routes.js ×54
│   ├── utils/                # ErrorApi, tokens JWT
│   └── app.js                # Express: monta la cadena y las rutas
├── server.js                 # Punto de entrada (HTTP en Render, HTTPS opcional en local)
└── .env.example              # Plantilla de variables
```

**Capas (N-tier):** rutas → controladores (presentación) → repositorios (negocio/acceso a datos) → ORM y
procedimientos de PostgreSQL (datos). Un controlador nunca escribe SQL; un repositorio nunca conoce HTTP.

**¿Dónde va el ORM?** En la capa de **modelos/repositorios**, no en un middleware: `models/database.js` crea el
cliente de Prisma (Singleton) y los repositorios lo usan (`prisma.facturas.findMany(...)`). Los middlewares solo
deciden si la petición sigue o se corta.

### Cadena de responsabilidad (orden real)

| # | Eslabón | Archivo | Corta con |
|---|---|---|---|
| 0 | HTTPS obligatorio + cabeceras (helmet, HSTS) | `seguridad.js` | 308 a https |
| 1 | CORS con lista blanca | `cors.js` | 403 |
| 2 | Logs (fecha, método, ruta, código, tiempo, usuario, IP) | `logs.js` | — |
| 3 | Autenticación JWT + cuenta activa · permiso por rol | `auth.js` | 401 · 403 |
| 4 | Validación de params, query y body (reglas de la BD) | `validacion.js` | 400 |
| 5 | Paginación (por defecto 20, **máximo estricto 100**) | `paginacion.js` | 400 |
| 6 | Hash bcrypt de claves (rutas de usuarios) | `hash.js` | 400 |
| 7 | Gestión de errores → JSON controlado | `errores.js` | 4xx / 500 |

### Formato de respuesta

```json
{ "ok": true, "mensaje": "…", "datos": { }, "paginacion": { "pagina": 1, "limite": 20, "total": 87, "paginas": 5 } }
{ "ok": false, "error": { "codigo": "VALIDACION", "mensaje": "Revisa los datos enviados.", "errores": [{ "campo": "cli_nombre", "mensaje": "Es obligatorio." }] } }
```

Códigos: 200, 201 (con cabecera `Location`), 400, 401, 403, 404, 405 (con `Allow` y la alternativa), 409, 413, 429, 500.

## Endpoints

- `GET /api` → catálogo de los 54 recursos con sus métodos y procesos.
- `GET /api/salud` → estado de la API y de la base (para Render).
- `POST /api/auth/login` `{ usuario, clave }` → `{ token, usuario, permisos }`
- `POST /api/auth/registro` `{ cedula, usuario, clave }` → crea la cuenta de un empleado activo (sin roles) o activa la que aún no tiene clave. Pública, con el mismo límite de intentos que el login.
- `GET /api/auth/perfil` · `POST /api/auth/cambiar-clave` · `POST /api/auth/logout`

En cada una de las 54 tablas (`/api/<tabla>`; los nombres con `_` van con `-`, ej. `/api/productos-menu`):

| Método | Ruta | Qué hace |
|---|---|---|
| GET | `/api/clientes?pagina=1&limite=20&q=texto&orden=-cli_nombre&estado_cli=ACT` | Lista paginada con búsqueda, filtros por columna y orden |
| GET | `/api/clientes/:id_cliente` | Un registro (claves compuestas: `/api/insxoc/:id_compra/:id_insumo`) |
| POST | `/api/clientes` | Crear |
| PUT | `/api/clientes/:id_cliente` | Reemplazar (exige el registro completo) |
| PATCH | `/api/clientes/:id_cliente` | Actualizar solo lo enviado |
| DELETE | `/api/clientes/:id_cliente` | Eliminar (físico) o inactivar (lógico), según la tabla |
| GET | `/api/clientes/opciones?q=texto` | `[{ v, t, e }]` (valor, texto, estado) para las listas desplegables de claves foráneas |

Con `?etiquetas=true` la lista y la ficha devuelven además `etiquetas`: el nombre legible de cada clave
foránea (ej. `{ id_usuario: { USR0000001: "admin" } }`), para que el ERP muestre nombres en vez de códigos.
`GET /api/tablero` entrega los indicadores del inicio del ERP (cada uno solo si el usuario tiene el permiso).

Los documentos con proceso no se borran: se anulan. Ejemplos de los **45 procesos** (llaman a los `sp_*` de la base):

```text
POST   /api/facturas                          { fac_descripcion: "Mesa 4" }  (abrir la cuenta)
POST   /api/facturas/:id_factura/productos    { id_producto, pxf_cantidad, modificadores: [...] }
DELETE /api/facturas/:id_factura/productos/:pxf_linea   (solo si aún no se envió)
POST   /api/facturas/:id_factura/enviar       (lo pendiente → comandas por área + descuenta inventario)
POST   /api/facturas/:id_factura/descuento    { valor, es_porcentaje }
POST   /api/facturas/:id_factura/aprobar      { id_cliente?, fac_formapago }  (cobrar: factura APR + asiento)
POST   /api/facturas/:id_factura/anular
POST   /api/compras/:id_compra/aprobar        → recepción → POST /api/recepciones/:id_recibo/recibir
POST   /api/reservas/:id_reserva/cancelar     { motivo }
POST   /api/pagos/:id_pago/nomina · /api/asientos/:id_asiento/aprobar · /api/usuarios/:id_usuario/restablecer-clave
```

La lista completa sale en `GET /api`.

## Seguridad

- **Login:** la clave se valida en PostgreSQL (`sp_login`, bcrypt con pgcrypto, bloqueo a los 5 intentos) y además
  hay un límite de 20 intentos por IP cada 15 minutos. La API entrega un **JWT** (HS256, 8 h).
- **Permisos:** en cada petición se consulta `fn_usuario_tiene_permiso` (módulo + acción); si a alguien le quitan un rol,
  pierde el acceso de inmediato. ADMINISTRADOR pasa todo. Los catálogos (ciudades, categorías…) los puede **leer**
  cualquier usuario con sesión, porque los usan todos los formularios; editarlos sigue siendo solo del administrador.
- **Sesiones:** cerrar sesión, restablecer o cambiar la clave invalidan los tokens anteriores.
- **Auditoría:** cada escritura corre en una transacción que fija `app.id_usuario` y `app.ip`; los triggers de la base
  guardan quién hizo qué en `log_auditoria`.
- **Sin inyección SQL:** el ORM parametriza todo y los procedimientos se llaman con `$1, $2…`.
- **Clave en claro nunca guardada:** `usr_passwordhash` no se devuelve jamás; el middleware `hash` convierte la clave a bcrypt.
- **CORS** con lista blanca (`CORS_ORIGENES`); **HTTPS** obligatorio en producción con HSTS.

## Cómo ponerla en marcha (en tu PC)

1. En Supabase (proyecto **domus-fuego**) → botón **Connect** → **Session pooler** → copia la cadena de conexión.
2. Abre `API/.env` y pega esa cadena en `DATABASE_URL`, reemplazando `PON_AQUI_TU_PASSWORD` por la contraseña de la base
   (si no la recuerdas: Supabase → Project Settings → Database → Reset database password). `JWT_SECRET` ya viene generado.
3. En la carpeta `API`:

   ```powershell
   npm install
   npm start
   ```

   Debe decir `API Domus Fuego escuchando en http://localhost:3000/api` y `Conexión con PostgreSQL: OK`.
4. Prueba: <http://localhost:3000/api/salud> y luego el login.

> Antes de poder ingresar, el usuario `admin` necesita su clave. Ponla tú en el SQL Editor de Supabase:
> `select sp_usuario_establecer_clave('admin', '<tu clave: 8+ caracteres, mayúsculas, minúsculas y números>');`

## Despliegue en Render

El archivo `render.yaml` está en la **raíz del repositorio** (Render lo busca ahí) y apunta a esta carpeta.

1. Sube el proyecto a GitHub (el `.gitignore` excluye `.env`, `node_modules` y certificados).
2. Render → **New → Blueprint** → elige el repositorio. Render lee `render.yaml` y crea el servicio
   `domus-fuego-api` (Root Directory `API`, build `npm ci`, start `npm start`, health check `/api/salud`).
3. Render pide solo `DATABASE_URL`: pega la misma cadena del *Session pooler* que usas en tu `.env`.
   `JWT_SECRET` lo genera Render y `CORS_ORIGENES` ya apunta a GitHub Pages (`https://jjamesrxzn7.github.io`).
4. La API queda en `https://domus-fuego-api.onrender.com/api`. Si Render le da otro nombre, cámbialo en la variable
   `URL_API` del repositorio de GitHub (Settings → Secrets and variables → Actions → Variables) y vuelve a publicar
   las interfaces.
5. En el plan gratuito el servicio se duerme tras 15 minutos sin uso: la primera petición tarda ~1 minuto.

## Si cambia la base de datos

`prisma/schema.prisma` y los `models/*.model.js` reflejan las tablas de los scripts 01–09 de `BaseDatos/supabase`.
No se usa `prisma migrate` (la estructura la manda la base). Si agregas o cambias una columna, actualiza ambos archivos y
ejecuta `npm run generate`.
