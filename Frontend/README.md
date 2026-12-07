# Domus Fuego · Web pública (React)

Sitio para clientes con inicio, carta (menú) y reservas en línea.
Desde la versión 2.0 está hecho con **React 19 + React Router 8**, y se compila con **Vite 8**.
La versión anterior (HTML, CSS y JavaScript sin framework) está guardada en `../_version-html/Frontend`.
La documentación completa de la migración está en `../docs/Migracion-React-Domus-Fuego.pdf`.

## Requisitos

- Node.js 20.19 o superior (probado con Node 24).

## Comandos

```powershell
npm install        # una sola vez
npm run dev        # servidor de desarrollo en http://127.0.0.1:5173 (recarga al guardar)
npm run build      # compila a la carpeta dist/
npm run preview    # sirve dist/ en http://127.0.0.1:5173 para probar la compilación
```

## Estructura

```
index.html                  Única página HTML: React dibuja dentro de <div id="raiz">
vite.config.js              Configuración de Vite
vercel.json                 Reescritura de rutas para Vercel (todas → index.html)
public/                     Se copia tal cual a dist/
  _redirects                Lo mismo para Netlify / Cloudflare Pages
  iconos.svg                Sprite con todos los íconos (antes estaban repetidos en cada HTML)
  fonts/  img/              Fuentes Inter y Alegreya, fotos y logos
src/
  main.jsx                  Rutas: /  /carta  /reservas  y 404 (las direcciones .html antiguas redirigen)
  estilos/estilos.css       Los mismos estilos de la versión HTML
  nucleo/                   Lógica sin React (se conservó de la versión anterior)
    config.js               Supabase, horario, teléfono, WhatsApp
    utilidades.js           Fechas en hora de Quito, horario, validaciones
    api.js                  Llamadas a la base de datos y mensajes de error claros
    menu-respaldo.json      Copia de la carta para cuando no hay conexión
  ganchos/                  useCarta (carta con caché y respaldo), useTitulo
  componentes/              Plantilla, Encabezado (menú móvil), Pie, Horario, Icono,
                            AvisoGlobal (avisos y límite de errores)
  paginas/                  Inicio, Carta, Reservas, NoEncontrada
```

## Publicar

`npm run build` genera `dist/`, que se sube a cualquier hosting estático. Como las direcciones
son "limpias" (`/carta`, `/reservas`), el hosting debe responder con `index.html` en cualquier ruta:

- **GitHub Pages (el que se usa):** lo hace el flujo `.github/workflows/pages.yml` en cada push a `main`.
  Compila con `VITE_BASE=/<repositorio>/` (el sitio vive en una subcarpeta), copia `index.html` como `404.html`
  para que `/carta` y `/reservas` abran directo, y publica el ERP en `/erp/`. Las imágenes usan `recurso()`
  (`src/componentes/Icono.jsx`) para respetar esa subcarpeta.
- **Vercel:** ya lo hace `vercel.json`. Directorio raíz `Frontend`, comando `npm run build`, salida `dist`.
- **Netlify / Cloudflare Pages:** ya lo hace `public/_redirects`.
- **Otro servidor:** configura que las rutas desconocidas devuelvan `index.html`.

## Conexión con la base de datos

`src/nucleo/config.js` tiene la URL del proyecto de Supabase y la clave **pública** (anon). Se pueden
cambiar sin tocar el código con variables de entorno (archivo `.env.local` o panel del hosting):

```
VITE_SUPABASE_URL=https://xxxx.supabase.co
VITE_SUPABASE_CLAVE_PUBLICA=eyJ...
VITE_URL_ERP=https://direccion-del-erp/#/ingresar
```

`VITE_URL_ERP` es el destino del botón **Acceso del personal** del pie de página. En desarrollo ya apunta
al ERP local (`http://127.0.0.1:5174/#/ingresar`). Al publicar, si no se define, el botón no aparece.

Nunca pongas la clave `service_role`: todo lo que empieza con `VITE_` termina dentro del JavaScript
público. La clave pública solo puede ejecutar `fn_menu_publico()` (carta sin costos) y
`sp_reserva_crear(...)` (reserva en estado PEN). Las tablas tienen RLS activo.

## Validaciones (doble capa)

Las reglas se revisan en el navegador, para avisar al instante, y otra vez en la base de datos
(`sp_reserva_crear`). La segunda capa es la que protege de verdad.

| Dato     | Regla |
|----------|-------|
| Nombre   | 2 a 60 caracteres, solo letras y espacios, sin repeticiones sin sentido |
| Teléfono | Celular `09XXXXXXXX`, fijo `0[2-7]XXXXXXX`, `+593…` o internacional; se rechazan números falsos |
| Fecha    | No en el pasado (hora de Quito) y máximo 60 días adelante |
| Hora     | Dentro del horario, cada 15 min, con 30 min de anticipación |
| Personas | 1 a 20 |
| Nota     | Opcional, máximo 250 caracteres, sin enlaces ni `< > { }` |
| Abuso    | Límites por teléfono y por minuto en la base, campo trampa y tiempo mínimo de llenado |

## Manejo de errores

- Los errores de negocio se muestran junto al campo que corresponde y en un resumen con enlaces.
- Los errores técnicos (sin conexión, 15 s de espera, servidor caído) se traducen a mensajes claros.
  Lo que el cliente ya escribió no se borra.
- Un **límite de errores** de React (`LimiteDeErrores`) atrapa fallos al dibujar una página y muestra
  un aviso con botón para recargar. Hay también un manejador global para errores fuera de React.
- Si la base no responde, la carta usa la copia de respaldo y lo avisa.
- React escapa todo el texto que dibuja. No se usa `dangerouslySetInnerHTML`.

## Accesibilidad (WCAG 2.2 AA)

- Enlace "Saltar al contenido", foco visible y todo usable con teclado.
- Al cambiar de página sin recargar, el foco pasa al título para que el lector de pantalla lo anuncie.
- Menú móvil con `aria-expanded`; se cierra con Esc o al elegir un enlace.
- Errores con `aria-invalid` y `aria-describedby`; respeta `prefers-reduced-motion` y el alto contraste.
- axe-core (WCAG 2.0/2.1/2.2 A y AA + buenas prácticas): **0 violaciones** en inicio, carta, reservas
  (también con errores) y 404.
