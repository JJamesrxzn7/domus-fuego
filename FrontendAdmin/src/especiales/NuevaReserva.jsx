/* Nueva reserva tomada por teléfono o en el local: la hora y las personas
   se eligen de listas (sin escribir), con máximo 60 días adelante. */
import DF from '../nucleo/index.js';
import FormularioDialogo from '../formularios/FormularioDialogo.jsx';

export function abrirNuevaReserva(app, nombre, ctx, terminar) {
  const col = (n) => DF.columna('reservas', n);
  const hoy = DF.ahora().fecha;
  const horarios = [];
  for (let m = 12 * 60; m <= 22 * 60; m += 30) {
    const h = Math.floor(m / 60);
    horarios.push({ v: `${String(h).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`, t: DF.hora(`${h}:${m % 60}`) });
  }
  const personas = Array.from({ length: 20 }, (_, i) => ({ v: String(i + 1), t: i === 0 ? '1 persona' : `${i + 1} personas` }));
  const ocasiones = ['Cumpleaños', 'Aniversario', 'Reunión de trabajo', 'Cita', 'Celebración familiar', 'Otra'].map((x) => ({ v: x, t: x }));

  return app.abrir((cerrar) => (
    <FormularioDialogo
      cerrar={cerrar}
      titulo="Nueva reserva"
      descripcion="Para reservas recibidas por teléfono o en el local. Las de la web llegan solas."
      textoGuardar="Registrar reserva"
      iconoGuardar="calendar-check"
      campos={[
        { n: 'res_origen', col: col('res_origen'), control: 'opciones', opciones: [{ v: 'TEL', t: 'Teléfono' }, { v: 'LOC', t: 'En el local' }], obligatorio: true, valor: 'TEL', etiqueta: '¿Cómo llegó la reserva?' },
        { n: 'res_nombre_contacto', col: col('res_nombre_contacto'), obligatorio: true },
        { n: 'res_telefono', col: col('res_telefono'), obligatorio: true, ayuda: 'Celular 09XXXXXXXX o fijo con código (02…).' },
        { n: 'res_fecha', col: col('res_fecha'), obligatorio: true, futuro: true, max: DF.sumarDias(hoy, 60), valor: hoy, ayuda: 'Hasta 60 días adelante.' },
        { n: 'res_hora', col: col('res_hora'), control: 'opciones', opciones: horarios, comoSelect: true, obligatorio: true, ayuda: 'Atendemos de 12:00 a 22:00.' },
        { n: 'res_num_personas', col: col('res_num_personas'), control: 'opciones', opciones: personas, comoSelect: true, obligatorio: true, valor: '2' },
        { n: 'res_ocasion', col: col('res_ocasion'), control: 'opciones', opciones: ocasiones, comoSelect: true, obligatorio: false },
        { n: 'res_mail', col: col('res_mail'), obligatorio: false },
        { n: 'res_observaciones', col: col('res_observaciones'), obligatorio: false, ancho: true, control: 'textolargo' },
      ]}
      validarExtra={(d) => {
        const e = {};
        if (d.res_fecha === hoy && d.res_hora && d.res_hora <= DF.ahora().hora) e.res_hora = 'Esa hora ya pasó. Elige una hora posterior.';
        return e;
      }}
      enviar={(d) => DF.api.accion(nombre, d)}
      alExito={terminar}
    />
  ));
}
