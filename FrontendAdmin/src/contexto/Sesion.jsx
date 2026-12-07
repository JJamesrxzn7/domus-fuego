/* =========================================================================
   Contexto de la sesión (antes el objeto DF.app de app.js).
   Lo crea <Aplicacion> después de verificar la sesión y cargar el esquema
   de permisos del rol. useApp() entrega:
     perfil, esquema
     puedeVer(tabla) · puedeEscribir(tabla) · puedeAccion(nombre)
     aviso, anunciar, abrir, confirmar   (avisos y diálogos)
     error(err, contexto) → trata un error de la API y devuelve el mensaje
     ir(ruta) · salir() · exigirCambioClave() · migas(items)
   ========================================================================= */
import { createContext, useContext } from 'react';
import DF from '../nucleo/index.js';

export const SesionContexto = createContext(null);
export const useApp = () => useContext(SesionContexto);

export const DESTINO = 'domus-erp-destino';

/** Guarda la página actual para volver a ella después de ingresar. */
export function recordarDestino() {
  const ruta = window.location.hash.replace(/^#/, '');
  if (ruta && !ruta.startsWith('/ingresar')) DF.almacen.guardar('sessionStorage', DESTINO, ruta);
}

/** Permisos a partir del esquema que entrega la API ({tabla: {puede_escribir, acciones}}). */
export function permisos(esquema) {
  return {
    puedeVer: (t) => Boolean(esquema[t]),
    puedeEscribir: (t) => Boolean(esquema[t]?.puede_escribir),
    puedeAccion: (n) => {
      const a = DF.accionesUI[n];
      return Boolean(a && esquema[a.tabla]?.acciones.includes(n));
    },
  };
}
