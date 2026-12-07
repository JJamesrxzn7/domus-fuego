/* Matriz de permisos de un rol, agrupada por módulo. Los cambios se guardan
   uno por uno (cada uno queda en la auditoría). ADMINISTRADOR es solo lectura. */
import { useEffect, useState } from 'react';
import DF from '../nucleo/index.js';
import Boton from '../componentes/Boton.jsx';
import Icono from '../componentes/Icono.jsx';
import { Vacio } from '../componentes/Valores.jsx';
import { textoRol, todas } from '../logica/registros.js';

export default function MatrizPermisos({ app, rol, recargar }) {
  const esAdmin = rol.rol_nombre === 'ADMINISTRADOR';
  const [datos, setDatos] = useState(null); // {porModulo, activos, existe}
  const [error, setError] = useState('');
  const [marcados, setMarcados] = useState(new Set());
  const [cambiado, setCambiado] = useState(false);
  const [guardando, setGuardando] = useState(false);

  useEffect(() => {
    let vivo = true;
    Promise.all([todas('permisos', { estado_prm: 'ACT' }), todas('rolesxpermisos', { id_rol: rol.id_rol })])
      .then(([permisos, asignados]) => {
        if (!vivo) return;
        const activos = new Set(asignados.filas.filter((x) => x.estado_rxp === 'ACT').map((x) => x.id_permiso));
        const existe = new Set(asignados.filas.map((x) => x.id_permiso));
        const porModulo = {};
        for (const p of permisos.filas) (porModulo[p.prm_modulo] ||= []).push(p);
        setDatos({ porModulo, activos, existe });
        setMarcados(new Set(activos));
      })
      .catch((e) => vivo && setError(app.error(e, 'permisos')));
    return () => { vivo = false; };
  }, [rol.id_rol]); // eslint-disable-line react-hooks/exhaustive-deps

  async function guardar() {
    const { activos, existe } = datos;
    const cambios = [];
    for (const id of marcados) {
      if (activos.has(id)) continue;
      cambios.push(existe.has(id)
        ? () => DF.api.guardar('rolesxpermisos', { estado_rxp: 'ACT' }, { id_rol: rol.id_rol, id_permiso: id })
        : () => DF.api.guardar('rolesxpermisos', { id_rol: rol.id_rol, id_permiso: id }, null));
    }
    for (const id of activos) {
      if (!marcados.has(id)) cambios.push(() => DF.api.guardar('rolesxpermisos', { estado_rxp: 'INA' }, { id_rol: rol.id_rol, id_permiso: id }));
    }
    if (!cambios.length) return app.aviso('No hay cambios que guardar.', 'info');
    const si = await app.confirmar({
      titulo: '¿Guardar los permisos?',
      texto: `Se aplicarán ${cambios.length} cambio(s) al rol ${rol.rol_nombre}. Afecta a todos los usuarios con este rol.`,
      aceptar: 'Guardar', icono: 'check',
    });
    if (!si) return;
    setGuardando(true);
    try {
      for (const f of cambios) await f(); // en orden: cada uno queda en la auditoría
      app.aviso(`Permisos de ${rol.rol_nombre} actualizados (${cambios.length} cambio(s)).`, 'ok');
      recargar();
    } catch (e) {
      app.error(e, 'permisos');
      setGuardando(false);
    }
  }

  return (
    <section className="tarjeta" aria-labelledby="tit-permisos">
      <div className="tarjeta__titulo">
        <h2 id="tit-permisos"><Icono nombre="key-round" />Permisos del rol</h2>
        {cambiado && !esAdmin && <Boton texto="Guardar permisos" icono="check" tono="primario" chico ocupado={guardando} textoOcupado="Guardando…" alClic={() => { guardar(); }} />}
      </div>
      <div className="tarjeta__cuerpo">
        {error && <Vacio texto={error} icono="circle-alert" />}
        {!error && !datos && <div className="esqueleto" />}
        {datos && (
          <>
            <p className="campo__ayuda">
              {esAdmin
                ? 'ADMINISTRADOR tiene acceso total siempre; estas casillas son solo informativas.'
                : 'Marca lo que este rol puede hacer y guarda. Los cambios se aplican en el siguiente ingreso de cada usuario.'}
            </p>
            {Object.entries(datos.porModulo).sort().map(([mod, lista]) => (
              <fieldset key={mod} className="campo" style={{ border: 0, padding: 0, margin: '0 0 1rem' }}>
                <legend>{textoRol(mod)}</legend>
                <div className="casillas">
                  {[...lista].sort((a, b) => a.prm_accion.localeCompare(b.prm_accion)).map((p) => (
                    <label key={p.id_permiso} className="casilla">
                      <input
                        type="checkbox"
                        value={p.id_permiso}
                        checked={esAdmin || marcados.has(p.id_permiso)}
                        disabled={esAdmin}
                        onChange={(e) => {
                          const nuevo = new Set(marcados);
                          if (e.target.checked) nuevo.add(p.id_permiso); else nuevo.delete(p.id_permiso);
                          setMarcados(nuevo);
                          setCambiado(true);
                        }}
                      />
                      <span>{textoRol(p.prm_accion)}<small>{p.prm_descripcion || ''}</small></span>
                    </label>
                  ))}
                </div>
              </fieldset>
            ))}
          </>
        )}
      </div>
    </section>
  );
}
