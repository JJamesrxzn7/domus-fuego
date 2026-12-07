/* =========================================================================
   DOMUS FUEGO ERP · Entrada de la capa de lógica
   Carga, en orden, los módulos que completan el objeto DF:
     utilidades → etiquetas → validación
   y luego el servicio de datos según el modo de config.js. El servicio se
   importa de forma diferida (import()), así que el de demostración y sus
   datos de ejemplo (≈350 KB) solo se descargan en modo demo.
   ========================================================================= */
import DF from './df.js';
import CONFIG from './config.js';
import './utilidades.js';
import './etiquetas.js';
import './validacion.js';

let servicio = null;

/** Prepara DF.api (demo o API real). Se llama una vez, antes de dibujar la aplicación. */
export function cargarServicio() {
  servicio ??= (CONFIG.modo === 'demo' ? import('./servicio-demo.js') : import('./servicio-api.js')).then(() => DF.api);
  return servicio;
}

export { CONFIG };
export default DF;
