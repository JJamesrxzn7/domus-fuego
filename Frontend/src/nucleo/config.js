/* =========================================================================
   DOMUS FUEGO · Configuración de la web pública
   Cambia aquí el horario, teléfono y WhatsApp: todo el sitio los toma de este archivo.
   ========================================================================= */

const CONFIG = Object.freeze({
  /* Conexión con Supabase. La clave es la PÚBLICA (rol anon): solo puede leer la carta
     (fn_menu_publico) y crear reservas (sp_reserva_crear). NUNCA pongas aquí la service_role.
     Se pueden reemplazar sin tocar el código con las variables VITE_SUPABASE_URL y
     VITE_SUPABASE_CLAVE_PUBLICA (archivo .env.local o el panel del hosting). */
  supabaseUrl: import.meta.env.VITE_SUPABASE_URL || 'https://cryatladsjnhjpgehnys.supabase.co',
  supabaseClavePublica:
    import.meta.env.VITE_SUPABASE_CLAVE_PUBLICA ||
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNyeWF0bGFkc2puaGpwZ2VobnlzIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY1MDAwMzEsImV4cCI6MjExMjA3NjAzMX0.N1Bm_X4hxaz156UcA9aLaB3Yw5E_IHThZrkMuC_lOCI',

  /** Dirección del ERP (botón "Acceso del personal" del pie de página).
      En desarrollo apunta al ERP local (npm run dev en FrontendAdmin, puerto 5174).
      Al publicar, define VITE_URL_ERP con la dirección real del ERP, por ejemplo
      https://erp.domusfuego.com/#/ingresar. Si queda vacía, el botón no se muestra. */
  urlErp: import.meta.env.VITE_URL_ERP || (import.meta.env.DEV ? 'http://127.0.0.1:5174/#/ingresar' : ''),

  /** Milisegundos máximos de espera por una respuesta del servidor. */
  tiempoMaximoRespuesta: 15000,

  restaurante: Object.freeze({
    nombre: 'Domus Fuego',
    direccion: 'García Moreno E2-55',
    ciudad: 'Quito 170901, Ecuador',
    /** Teléfono en formato internacional, p. ej. '+593991234567'. Vacío = no se muestra. */
    telefono: '',
    /** WhatsApp en formato internacional sin '+', p. ej. '593991234567'. Vacío = no se muestra. */
    whatsapp: '',
    zonaHoraria: 'America/Guayaquil',
    mapa: 'https://www.google.com/maps/search/?api=1&query=Domus+Fuego+Garc%C3%ADa+Moreno+E2-55+Quito',
    /** Horario por día (0 = domingo … 6 = sábado). null = cerrado.
        Debe estar dentro de RESERVA_HORA_INICIO / RESERVA_HORA_FIN de la base de datos. */
    horario: Object.freeze({
      0: { abre: '12:00', cierra: '22:00' },
      1: { abre: '12:00', cierra: '22:00' },
      2: { abre: '12:00', cierra: '22:00' },
      3: { abre: '12:00', cierra: '22:00' },
      4: { abre: '12:00', cierra: '22:00' },
      5: { abre: '12:00', cierra: '23:00' },
      6: { abre: '12:00', cierra: '23:00' },
    }),
  }),

  reservas: Object.freeze({
    minutosAntesDelCierre: 60, // última reserva: 1 h antes de cerrar
    intervaloMinutos: 30, // 12:00, 12:30, 13:00…
    anticipacionMinutos: 30, // igual que RESERVA_MINUTOS_ANTICIPACION en la base
    diasMaximos: 60, // igual que RESERVA_DIAS_MAX
    maxPersonas: 20, // igual que RESERVA_MAX_PERSONAS_WEB
    ocasiones: Object.freeze(['Cumpleaños', 'Aniversario', 'Negocios', 'Cita']),
    largoNombre: 60,
    largoTelefono: 16,
    largoNota: 250,
  }),
});

export default CONFIG;
