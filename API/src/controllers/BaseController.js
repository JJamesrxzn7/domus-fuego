/* =========================================================================
   CONTROLADOR BASE (la "C" de MVC, adaptada a una API sin vistas)
   -------------------------------------------------------------------------
   - Recibe la petición YA validada por la cadena de middlewares.
   - Llama al repositorio (nunca escribe SQL).
   - Responde siempre con el mismo formato JSON y el código HTTP correcto:
       éxito → { ok: true, mensaje?, datos, paginacion? }
       error → { ok: false, error: { codigo, mensaje, campo?, errores? } }
     200 OK · 201 Created · 400 Bad Request · 401 Unauthorized ·
     403 Forbidden · 404 Not Found · 405 Method Not Allowed · 409 Conflict ·
     500 Internal Server Error
   Cada tabla tiene su controlador hijo en controllers/<tabla>.controller.js.
   ========================================================================= */
'use strict';

class BaseController {
  /** @param {import('../repositories/BaseRepository')} repositorio */
  constructor(repositorio) {
    this.repo = repositorio;
    this.modelo = repositorio.modelo;
    // Métodos enlazados: Express los recibe sueltos (controlador.listar).
    for (const m of ['listar', 'obtener', 'opciones', 'crear', 'reemplazar', 'actualizar', 'eliminar']) {
      this[m] = this[m].bind(this);
    }
  }

  /** GET /api/<tabla> → 200 con la página pedida (máximo 100 registros). */
  async listar(req, res) {
    const { pagina, limite, salto } = req.paginacion;
    const { datos, total } = await this.repo.listar({ salto, limite, ...req.consulta });
    res.set('X-Total-Count', String(total));
    res.status(200).json({
      ok: true,
      datos,
      paginacion: { pagina, limite, total, paginas: Math.max(1, Math.ceil(total / limite)) },
      // ?etiquetas=true → nombres legibles de las llaves foráneas de esta página
      ...(req.query.etiquetas === 'true' ? { etiquetas: await this.repo.etiquetas(datos) } : {}),
    });
  }

  /** GET /api/<tabla>/:id → 200, o 404 si no existe. */
  async obtener(req, res) {
    const datos = await this.repo.obtenerPorId(req.params);
    res.status(200).json({
      ok: true,
      datos,
      ...(req.query.etiquetas === 'true' ? { etiquetas: await this.repo.etiquetas([datos]) } : {}),
    });
  }

  /** GET /api/<tabla>/opciones?q=&inactivos=true → [{ v, t, e }] para selectores. */
  async opciones(req, res) {
    const { filtros, q } = req.consulta;
    const datos = await this.repo.opciones({ filtros, q, inactivos: req.query.inactivos === 'true' });
    res.status(200).json({ ok: true, datos });
  }

  /** POST /api/<tabla> → 201 Created con el registro y su ubicación. */
  async crear(req, res) {
    const datos = await this.repo.crear(req.body, req.contexto);
    res.location(`${req.baseUrl}/${this.modelo.pk.map((c) => encodeURIComponent(datos[c])).join('/')}`);
    res.status(201).json({ ok: true, mensaje: `${this.modelo.titulo}: registro creado.`, datos });
  }

  /** PUT /api/<tabla>/:id → reemplaza el registro completo (validado como completo). */
  async reemplazar(req, res) {
    const datos = await this.repo.actualizar(req.params, req.body, req.contexto, req.camposProtegidos);
    res.status(200).json({ ok: true, mensaje: 'Registro actualizado.', datos });
  }

  /** PATCH /api/<tabla>/:id → actualiza solo los campos enviados. */
  async actualizar(req, res) {
    const datos = await this.repo.actualizar(req.params, req.body, req.contexto, req.camposProtegidos);
    res.status(200).json({ ok: true, mensaje: 'Cambios guardados.', datos });
  }

  /** DELETE /api/<tabla>/:id → elimina (físico) o inactiva (lógico). */
  async eliminar(req, res) {
    const r = await this.repo.eliminar(req.params, req.contexto);
    const mensaje = r.modo === 'logico' ? 'Registro inactivado (se conserva para el historial).' : 'Registro eliminado.';
    res.status(200).json({ ok: true, mensaje, datos: r.registro || null });
  }

  /**
   * Procesos de negocio: POST /api/<tabla>/:id/<accion>.
   * Devuelve un manejador para la acción `nombre` declarada en el modelo.
   */
  accion(nombre) {
    const def = this.modelo.acciones[nombre];
    return async (req, res) => {
      const resultado = await this.repo[nombre](req.params, req.body, req.contexto);
      const mensaje = typeof def.mensaje === 'function' ? def.mensaje(resultado) : def.mensaje;
      const datos = resultado === undefined || resultado === null || resultado === '' ? null : { resultado };
      if (def.crea && resultado) {
        res.location(`${req.baseUrl}/${encodeURIComponent(resultado)}`);
        return res.status(201).json({ ok: true, mensaje, datos: { id: resultado } });
      }
      return res.status(200).json({ ok: true, mensaje, datos });
    };
  }
}

module.exports = BaseController;
