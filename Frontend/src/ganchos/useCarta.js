/* =========================================================================
   Gancho (hook) de la carta, compartido por Inicio y Carta:
   1. Muestra al instante la copia guardada en esta pestaña (sessionStorage)
      o, si no hay, la copia de respaldo que viene con el sitio.
   2. Si no había copia guardada, pide la carta actual a la base de datos.
   3. Si la base no responde, se queda con el respaldo y lo informa (respaldo: true).
   ========================================================================= */
import { useEffect, useState } from 'react';
import { api, ErrorApi, sanearCarta } from '../nucleo/api.js';
import { almacen } from '../nucleo/utilidades.js';
import MENU_RESPALDO from '../nucleo/menu-respaldo.json';

const CLAVE_CACHE = 'domus-carta-v2';

export default function useCarta() {
  const [estado, setEstado] = useState(() => {
    const cache = sanearCarta(almacen.leer('sessionStorage', CLAVE_CACHE));
    return { carta: cache || sanearCarta(MENU_RESPALDO) || [], deServidor: Boolean(cache), respaldo: false };
  });

  useEffect(() => {
    if (estado.deServidor) return undefined;
    const control = new AbortController();
    api.obtenerCarta(control.signal)
      .then((carta) => {
        almacen.guardar('sessionStorage', CLAVE_CACHE, carta);
        setEstado({ carta, deServidor: true, respaldo: false });
      })
      .catch((e) => {
        if (control.signal.aborted) return; // la página se cerró antes de recibir la respuesta
        // La carta guardada ya está visible: solo se informa sin bloquear al cliente.
        if (!(e instanceof ErrorApi)) console.error('[Domus Fuego] Error al cargar la carta', e);
        setEstado((s) => ({ ...s, respaldo: true }));
      });
    return () => control.abort();
    // Solo al montar: la carta se pide una vez por visita.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  return estado;
}
