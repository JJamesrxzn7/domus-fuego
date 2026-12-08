/* =========================================================================
   Acciones sobre registros, llamables desde cualquier botón:
     abrirRegistro(app, tabla, op)   crear o editar (antes form.registro)
     ejecutarAccion(app, nombre, ctx) procesos: aprobar, anular, agregar
                                      línea… (antes form.accion)
     borrarRegistro(app, tabla, fila) eliminar o inactivar
     verEnDialogo(app, tabla, fila, etiquetas, recargar) registros de clave compuesta
   Todas abren diálogos con app.abrir(), que devuelve una promesa.
   ========================================================================= */
import DF from '../nucleo/index.js';
import Boton from '../componentes/Boton.jsx';
import Dialogo from '../componentes/Dialogo.jsx';
import Ficha from '../componentes/Ficha.jsx';
import FormularioDialogo from './FormularioDialogo.jsx';
import { abrirAgregarProducto } from '../especiales/AgregarProducto.jsx';
import { abrirNuevaReserva } from '../especiales/NuevaReserva.jsx';
import { abrirNuevoUsuario } from '../especiales/NuevoUsuario.jsx';
import {
  aplanar, defectoLiteral, esRo, limpiarCache, mayus, meta, nombreRegistro, puedeEditar, textoValor,
} from '../logica/registros.js';

const ESPECIALES = { producto: abrirAgregarProducto, reserva: abrirNuevaReserva, usuario: abrirNuevoUsuario };

/** Abre un formulario en un diálogo. Resuelve con 'ok' si se guardó. */
export const abrirFormulario = (app, op) => app.abrir((cerrar) => <FormularioDialogo {...op} cerrar={cerrar} />);

/* =========================== CREAR / EDITAR =========================== */
/** op: {fila (para editar), etiquetas, fijos: {col: valor}, textosFijos: {col: texto}, alGuardar(clave)} */
export function abrirRegistro(app, tabla, op = {}) {
  const m = meta(tabla);
  const info = DF.tablas[tabla];
  const editar = Boolean(op.fila);
  const defs = [];
  for (const col of m.columnas) {
    const n = col.n;
    const control = DF.tipoControl(col);
    if (control === 'json' || esRo(m, n)) continue;
    const fijo = op.fijos && n in op.fijos;
    if (col.pk && col.por_defecto && !fijo) continue; // código automático
    if (!editar && /^estado_/.test(n) && col.por_defecto && !fijo) continue; // nace activo
    if (fijo || (editar && col.pk)) {
      const v = fijo ? op.fijos[n] : op.fila[n];
      const textoFk = op.textosFijos?.[n] || op.etiquetas?.[n]?.[String(v).trim()] || null;
      defs.push({ n, col, tabla, soloLectura: true, valor: v, textoValor: textoFk || textoValor(tabla, n, v, op.etiquetas) });
      continue;
    }
    defs.push({
      n, col, tabla,
      valor: editar ? op.fila[n] : defectoLiteral(col),
      obligatorio: col.obligatorio && control !== 'bool',
      textoValor: editar && col.fk ? op.etiquetas?.[n]?.[String(op.fila[n] ?? '').trim()] : null,
      ancho: control === 'textolargo' || (col.largo || 0) > 120,
    });
  }
  if (!defs.some((d) => !d.soloLectura)) {
    app.aviso('Este registro no tiene datos que se puedan editar.', 'info');
    return Promise.resolve(null);
  }
  return abrirFormulario(app, {
    titulo: editar ? `Editar ${info.s}` : `Nuevo: ${info.s}`,
    descripcion: editar ? nombreRegistro(tabla, op.fila) : info.d,
    campos: defs,
    textoGuardar: editar ? 'Guardar cambios' : 'Crear',
    validarExtra(datos) {
      const fila = { ...(op.fila || {}), ...datos };
      for (const [k, v] of Object.entries(fila)) { const c = DF.columna(tabla, k); if (c) fila[k] = DF.normalizar(c, v); }
      const err = {};
      for (const r of DF.reglasTabla[tabla] || []) if (!r.prueba(fila)) err[r.campo] = r.mensaje;
      return err;
    },
    enviar(datos) {
      const envio = {};
      for (const d of defs) {
        if (d.soloLectura && !(op.fijos && d.n in op.fijos)) continue;
        envio[d.n] = datos[d.n];
      }
      const clave = editar ? Object.fromEntries(m.pk.map((c) => [c, op.fila[c]])) : null;
      return DF.api.guardar(tabla, envio, clave);
    },
    alExito(clave) {
      limpiarCache();
      app.aviso(editar ? `Se guardaron los cambios (${info.s}).` : `Listo: se registró ${info.s}.`, 'ok');
      op.alGuardar?.(clave);
    },
  });
}

/* =========================== PROCESOS =========================== */
/** Columna equivalente para campos que no son de una tabla. */
function colVirtual(def) {
  if (def.tipo === 'numeric') return { n: def.n, tipo: 'numeric', precision: 12, escala: def.escala ?? 2, reglas: def.min !== undefined ? [`${def.n} >= ${def.min}`] : [] };
  return { n: def.n, tipo: 'varchar', largo: 150, reglas: [] };
}

/** ctx: {doc: fila del documento, linea: fila de la línea, etiquetasLinea, alTerminar(resultado)} */
export async function ejecutarAccion(app, nombre, ctx = {}) {
  const def = DF.accionesUI[nombre];
  const m = meta(def.tabla);
  const base = {};
  if (!def.crea && ctx.doc) base[m.pk[0]] = ctx.doc[m.pk[0]];
  const nombreDoc = ctx.doc ? nombreRegistro(def.tabla, ctx.doc) : '';
  const singular = DF.tablas[def.tabla].s;

  const terminar = (r) => {
    limpiarCache();
    const ok = r?.ok !== false;
    app.aviso(r?.mensaje || 'Listo.', ok ? 'ok' : 'aviso', ok ? 6000 : 10000);
    ctx.alTerminar?.(r);
  };

  if (def.especial) return ESPECIALES[def.especial](app, nombre, ctx, terminar);

  if (def.campos) {
    // obligatorioSi: campos que se exigen según el caso. prueba(ctx) → promesa de booleano (¿aplica a
    // este registro?), cuando(datos) → ¿se exige con lo escrito? (sin cuando, siempre), ayuda, mensaje.
    const exigidos = new Set();
    for (const f of def.campos) {
      if (f.obligatorioSi && await f.obligatorioSi.prueba(ctx).catch(() => false)) exigidos.add(f.n);
    }
    const defs = def.campos.map((f) => {
      const col = f.de ? DF.columna(f.de, f.n) : colVirtual(f);
      const control = { opciones: 'opciones', clave: 'clave', date: 'fecha', numeric: 'decimal' }[f.tipo] || null;
      let valor = f.valor ?? null;
      if (ctx.linea && ctx.linea[f.n] !== undefined) valor = ctx.linea[f.n];
      // Al recibir, se precarga lo pedido para no tener que escribirlo.
      if (nombre === 'recepcion_registrar_linea' && f.n === 'ixr_qty_recibida' && !(Number(valor) > 0)) valor = ctx.linea?.ixr_cantidad;
      if (valor === null && col && f.de && !f.fijo) valor = defectoLiteral(col);
      // Con valor por defecto precargado también es obligatorio (no se puede dejar vacío).
      const obligatorio = f.opcional ? false : f.obligatorio ?? Boolean(col && f.de && col.obligatorio && DF.tipoControl(col) !== 'bool' && (!col.por_defecto || valor !== null));
      return {
        n: f.n, col, tabla: f.de, etiqueta: f.etiqueta, ayuda: exigidos.has(f.n) ? f.obligatorioSi.ayuda : f.ayuda, opciones: f.opciones, control, futuro: f.futuro, filtro: f.filtro,
        soloDe: typeof f.soloDe === 'function' ? f.soloDe(ctx.doc || {}) : f.soloDe,
        obligatorio: f.n === 'ixr_qty_recibida' || (exigidos.has(f.n) && !f.obligatorioSi.cuando) ? true : obligatorio, valor,
        marcado: exigidos.has(f.n), // lleva el asterisco aunque se exija solo en algunos casos min: f.min,
        soloLectura: f.fijo, textoValor: f.fijo ? (ctx.etiquetasLinea?.[f.n]?.[String(valor).trim()] || String(valor ?? '')) : null,
        comoSelect: f.tipo === 'opciones' && Object.keys(f.opciones || {}).length > 4, generar: f.tipo === 'clave',
      };
    });
    const descripcion = nombreDoc ? `${mayus(singular)} ${nombreDoc}` : DF.tablas[def.tabla].d;
    return abrirFormulario(app, {
      titulo: ctx.titulo || def.texto,
      descripcion: ctx.nota ? `${descripcion}. ${ctx.nota}` : descripcion,
      campos: defs,
      textoGuardar: ctx.textoGuardar || (def.crea ? 'Crear' : def.texto),
      iconoGuardar: ctx.iconoGuardar || def.icono,
      tonoGuardar: ctx.tonoGuardar || (def.tono === 'peligro' ? 'primario' : def.tono || 'primario'),
      validarExtra(datos) {
        const err = {};
        for (const f of def.campos) {
          const c = exigidos.has(f.n) && f.obligatorioSi.cuando;
          if (c && c(datos) && (datos[f.n] === null || datos[f.n] === undefined || datos[f.n] === '')) err[f.n] = f.obligatorioSi.mensaje;
        }
        const t = def.linea || def.porLinea;
        if (!t || !DF.reglasTabla[t]) return err;
        const fila = { ...(ctx.linea || {}), ...datos };
        for (const [k, v] of Object.entries(fila)) { const c = DF.columna(t, k); if (c) fila[k] = DF.normalizar(c, v); }
        if (t === 'ctaxasi') { fila.cxa_debe = fila.cxa_debe ?? 0; fila.cxa_haber = fila.cxa_haber ?? 0; }
        for (const r of DF.reglasTabla[t]) if (r.campo in datos && !r.prueba(fila)) err[r.campo] = r.mensaje;
        return err;
      },
      enviar(datos) {
        const p = { ...base, ...datos };
        for (const f of def.campos) if (f.soloVer) delete p[f.n]; // se muestra para orientar, la API no lo recibe
        if ('es_porcentaje' in p) p.es_porcentaje = p.es_porcentaje === 'true';
        // ctx.despues: proceso del documento que sigue al guardar (ej. confirmar la recepción).
        if (!ctx.despues) return DF.api.accion(nombre, p);
        return DF.api.accion(nombre, p).then(() => DF.api.accion(ctx.despues, base));
      },
      alExito: terminar,
    });
  }

  if (def.confirmar) {
    const si = await app.confirmar({
      titulo: `¿${def.texto}${nombreDoc ? ' ' + singular + ' ' + nombreDoc : ''}?`,
      texto: def.confirmar, aceptar: def.texto, icono: def.icono,
      tono: def.tono === 'peligro' ? 'peligro' : def.tono || 'primario',
    });
    if (!si) return null;
  }
  try {
    const r = await DF.api.accion(nombre, base);
    terminar(r);
    return r;
  } catch (err) {
    app.error(err, nombre);
    return null;
  }
}

/* =========================== ELIMINAR / INACTIVAR =========================== */
export async function borrarRegistro(app, tabla, fila, alTerminar) {
  const info = DF.tablas[tabla];
  const fisico = meta(tabla).d === 'fis';
  const nombre = nombreRegistro(tabla, fila);
  const si = await app.confirmar({
    titulo: fisico ? `¿Eliminar ${info.s}?` : `¿Inactivar ${info.s}?`,
    texto: fisico
      ? `Se eliminará "${nombre}". Esta acción no se puede deshacer.`
      : `"${nombre}" dejará de aparecer en las listas de selección. Podrás activarlo de nuevo editándolo.`,
    aceptar: fisico ? 'Eliminar' : 'Inactivar', icono: fisico ? 'trash-2' : 'ban', tono: 'peligro',
  });
  if (!si) return;
  try {
    const clave = Object.fromEntries(meta(tabla).pk.map((c) => [c, fila[c]]));
    const r = await DF.api.eliminar(tabla, clave);
    limpiarCache();
    app.aviso(r === 'inactivado' ? `"${nombre}" quedó inactivo.` : `"${nombre}" fue eliminado.`, 'ok');
    alTerminar?.();
  } catch (e) {
    app.error(e, 'eliminar ' + tabla);
  }
}

/* =========================== FICHA EN DIÁLOGO =========================== */
/** Para registros de clave compuesta (líneas), que no tienen página propia. */
export function verEnDialogo(app, tabla, fila, etiquetas, recargar, filaPadre, tPadre) {
  const propias = aplanar(etiquetas, fila);
  const editable = puedeEditar(app, tabla, fila, filaPadre, tPadre);
  return app.abrir((cerrar) => (
    <Dialogo
      titulo={mayus(DF.tablas[tabla].s)}
      descripcion={nombreRegistro(tabla, fila)}
      alCancelar={() => cerrar()}
      pie={
        <>
          {editable && (
            <Boton texto="Editar" icono="pencil" alClic={() => { cerrar(); abrirRegistro(app, tabla, { fila, etiquetas: propias, alGuardar: recargar }); }} />
          )}
          <Boton texto="Cerrar" alClic={() => cerrar()} />
        </>
      }
    >
      <Ficha app={app} tabla={tabla} fila={fila} etiquetas={propias} alNavegar={() => cerrar()} />
    </Dialogo>
  ));
}
