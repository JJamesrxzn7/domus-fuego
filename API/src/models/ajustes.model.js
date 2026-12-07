/* =========================================================================
   MODELO · Ajustes de inventario (tabla "ajustes")
   Módulo: Inventario · permisos INVENTARIO
   Mermas, caducidades, daños o diferencias de conteo. Se aprueban o anulan.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'ajustes',
  ruta: 'ajustes',
  titulo: 'Ajustes de inventario',
  modulo: 'INVENTARIO',
  permisoVer: 'VER',
  permisoEditar: 'AJUSTAR',
  pk: ['id_ajuste'],
  crear: false, // se crea con su proceso (ver acciones)
  editar: true,
  eliminar: null,
  soloLectura: ['aju_fechahora', 'aju_num_produc', 'estado_aju'],
  ocultas: [],
  busqueda: ['id_ajuste', 'aju_descripcion'],
  etiqueta: ['id_ajuste', 'aju_descripcion'], // columnas que forman el nombre legible del registro
  orden: [['aju_fechahora', 'desc']],
  columnaFecha: 'aju_fechahora',
  condicion: { columna: 'estado_aju', valores: ['ABI'] },
  padre: null,
  columnas: {
    id_ajuste: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_empleado: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'empleados', columna: 'id_empleado' } },
    aju_descripcion: { tipo: 'varchar', largo: 60, requerido: true },
    aju_fechahora: { tipo: 'fechahora', requerido: true, defecto: true },
    aju_num_produc: { tipo: 'entero', requerido: true, defecto: true },
    user_id: { tipo: 'char', largo: 10, defecto: true, generado: true, fk: { tabla: 'usuarios', columna: 'id_usuario' } },
    estado_aju: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ABI', 'APR', 'ANU'] },
  },
  acciones: {
    registrar: {
      metodo: 'post', ruta: '/', permiso: 'AJUSTAR', crea: true,
      descripcion: 'Crea un ajuste abierto (sp_ajuste_crear). Si no envías id_empleado se usa el del usuario.',
      parametros: {
        id_empleado: { tipo: 'char', largo: 10 },
        aju_descripcion: { tipo: 'varchar', largo: 60, requerido: true },
      },
      mensaje: 'Ajuste creado. Agrega los lotes afectados.',
    },
    agregarLote: {
      metodo: 'post', ruta: '/:id_ajuste/lotes', permiso: 'AJUSTAR',
      descripcion: 'Agrega un lote al ajuste (sp_ajuste_agregar_lote).',
      parametros: {
        id_lote: { tipo: 'char', largo: 10, requerido: true },
        ixa_cantidad: { tipo: 'decimal', precision: 10, escala: 2, distintoDe: 0, requerido: true },
        ixa_tipo_motivo: { tipo: 'varchar', largo: 25, valores: ['CADUCIDAD', 'MERMA_COCINA', 'MERMA_PORCIONAMIENTO', 'DAÑO', 'ROBO', 'CONTEO'], requerido: true },
        ixa_observacion: { tipo: 'varchar', largo: 150 },
      },
      mensaje: 'Lote agregado al ajuste.',
    },
    aprobar: {
      metodo: 'post', ruta: '/:id_ajuste/aprobar', permiso: 'APROBAR_AJUSTE',
      descripcion: 'Aprueba el ajuste y actualiza el inventario.',
      mensaje: 'Ajuste aprobado: el inventario fue actualizado.',
    },
    anular: {
      metodo: 'post', ruta: '/:id_ajuste/anular', permiso: 'APROBAR_AJUSTE',
      descripcion: 'Anula el ajuste.',
      mensaje: 'Ajuste anulado.',
    },
  },
});
