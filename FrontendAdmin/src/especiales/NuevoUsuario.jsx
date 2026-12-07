/* Nuevo usuario: se elige un empleado activo sin usuario, se sugiere el
   nombre de usuario, se genera una clave temporal y se marcan los roles. */
import { useState } from 'react';
import DF from '../nucleo/index.js';
import FormularioDialogo from '../formularios/FormularioDialogo.jsx';
import { textoRol, todas } from '../logica/registros.js';

/** Casillas de roles. Escribe la selección en `elegidos` (un Set compartido con el formulario). */
function CasillasRoles({ roles, elegidos, error, alCambiar }) {
  const [, refrescar] = useState(0);
  return (
    <fieldset className="campo ancho-completo" style={{ border: 0, padding: 0 }} aria-describedby="roles-error">
      <legend>Roles <span className="requerido" aria-hidden="true">*</span></legend>
      <div className="casillas">
        {roles.map((r) => (
          <label key={r.id_rol} className="casilla">
            <input
              type="checkbox"
              name="roles"
              value={r.id_rol}
              checked={elegidos.has(r.id_rol)}
              onChange={(e) => {
                if (e.target.checked) elegidos.add(r.id_rol); else elegidos.delete(r.id_rol);
                refrescar((x) => x + 1);
                alCambiar();
              }}
            />
            <span>{textoRol(r.rol_nombre)}<small>{r.rol_descripcion || ''}</small></span>
          </label>
        ))}
      </div>
      <p className="error-campo" id="roles-error" hidden={!error}>{error || ''}</p>
    </fieldset>
  );
}

export async function abrirNuevoUsuario(app, nombre, ctx, terminar) {
  let empleados, usuarios, roles;
  try {
    [empleados, usuarios, roles] = await Promise.all([todas('empleados', { estado_emp: 'ACT' }), todas('usuarios'), todas('roles', { estado_rol: 'ACT' })]);
  } catch (e) {
    app.error(e, 'usuario');
    return null;
  }
  const conUsuario = new Set(usuarios.filas.map((u) => u.id_empleado));
  const libres = empleados.filas.filter((e) => !conUsuario.has(e.id_empleado));
  if (!libres.length) {
    app.aviso('Todos los empleados activos ya tienen usuario. Registra primero al empleado en Talento humano.', 'info', 9000);
    return null;
  }
  const existentes = new Set(usuarios.filas.map((u) => u.usr_username));
  const sugerir = (e) => {
    const base = DF.sinTildes(`${e.emp_nombre1[0]}${e.emp_apellido1}`).replace(/[^a-z0-9]/g, '').slice(0, 26);
    let u = base;
    let i = 2;
    while (existentes.has(u)) u = base + i++;
    return u;
  };
  const elegidos = new Set();
  let tocado = false; // si el usuario escribió el nombre, ya no se sugiere

  return app.abrir((cerrar) => (
    <FormularioDialogo
      cerrar={cerrar}
      titulo="Nuevo usuario"
      descripcion="Cada usuario pertenece a un empleado. En su primer ingreso deberá cambiar la clave temporal."
      textoGuardar="Crear usuario"
      iconoGuardar="user-plus"
      campos={[
        {
          n: 'id_empleado', col: DF.columna('usuarios', 'id_empleado'), control: 'opciones', comoSelect: true, obligatorio: true,
          opciones: libres.map((e) => ({ v: e.id_empleado, t: `${e.emp_apellido1} ${e.emp_nombre1} · ${e.emp_cedula}` })),
          ayuda: 'Solo aparecen empleados activos que aún no tienen usuario.',
        },
        { n: 'usr_username', col: DF.columna('usuarios', 'usr_username'), obligatorio: true, ayuda: 'Se sugiere al elegir el empleado. Minúsculas, números, punto o guion.' },
        {
          n: 'clave', col: { n: 'clave', tipo: 'varchar', largo: 72, reglas: [] }, control: 'clave', generar: true, obligatorio: true,
          etiqueta: 'Clave temporal', ayuda: 'Mínimo 8 caracteres con letras y números. Entrégala al usuario en persona.',
        },
      ]}
      alCambiar={(n, crudo, poner) => {
        if (n === 'usr_username') tocado = true;
        if (n === 'id_empleado' && !tocado) {
          const e = libres.find((x) => x.id_empleado === crudo);
          if (e) poner('usr_username', sugerir(e));
        }
      }}
      extra={({ errores, limpiarError, sucio }) => (
        <CasillasRoles
          roles={roles.filas}
          elegidos={elegidos}
          error={errores.roles}
          alCambiar={() => { sucio(); limpiarError('roles'); }}
        />
      )}
      validarExtra={(d) => {
        const e = {};
        if (d.usr_username && existentes.has(String(d.usr_username).toLowerCase())) e.usr_username = 'Ese nombre de usuario ya existe.';
        if (!elegidos.size) e.roles = 'Elige al menos un rol.';
        return e;
      }}
      enviar={(d) => DF.api.accion(nombre, { ...d, usr_username: String(d.usr_username || '').toLowerCase(), roles: [...elegidos] })}
      alExito={terminar}
    />
  ));
}
