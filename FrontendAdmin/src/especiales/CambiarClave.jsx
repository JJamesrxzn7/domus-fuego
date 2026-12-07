/* Cambio de clave. Con obligatorio = true (clave temporal) no se puede
   cerrar: solo cambiar la clave o "Salir del sistema". */
import DF from '../nucleo/index.js';
import FormularioDialogo from '../formularios/FormularioDialogo.jsx';

const pseudo = (n) => ({ n, tipo: 'varchar', largo: 72, reglas: [] });

export function abrirCambiarClave(app, obligatorio) {
  return app.abrir((cerrar) => (
    <FormularioDialogo
      cerrar={cerrar}
      obligatorio={obligatorio}
      chico
      titulo={obligatorio ? 'Crea tu nueva clave' : 'Cambiar mi clave'}
      descripcion={obligatorio ? 'Por seguridad, debes cambiar la clave temporal antes de continuar.' : 'Usa al menos 8 caracteres combinando letras y números.'}
      textoGuardar="Cambiar clave"
      iconoGuardar="key-round"
      campos={[
        // La clave actual no se valida con las reglas nuevas: solo que no esté vacía.
        { n: 'clave_actual', col: pseudo('clave_actual'), control: 'clave', obligatorio: true, sinReglas: true, autocompletar: 'current-password', etiqueta: obligatorio ? 'Clave temporal' : 'Clave actual' },
        { n: 'clave_nueva', col: pseudo('clave_nueva'), control: 'clave', obligatorio: true, etiqueta: 'Nueva clave', ayuda: 'Mínimo 8 caracteres, con letras y números. No uses la misma de antes.' },
        { n: 'clave_repetir', col: pseudo('clave_repetir'), control: 'clave', obligatorio: true, etiqueta: 'Repite la nueva clave' },
      ]}
      validarExtra={(d) => {
        const e = {};
        if (d.clave_nueva && d.clave_repetir && d.clave_nueva !== d.clave_repetir) e.clave_repetir = 'Las claves no coinciden.';
        if (d.clave_nueva && d.clave_nueva === d.clave_actual) e.clave_nueva = 'La nueva clave debe ser distinta de la actual.';
        return e;
      }}
      enviar={(d) => DF.api.cambiarClave(d.clave_actual, d.clave_nueva)}
      alExito={(r) => {
        app.aviso(r.mensaje, 'ok');
        if (obligatorio) window.location.reload(); // vuelve a cargar la sesión ya sin la marca
      }}
    />
  ));
}
