/* =========================================================================
   DOMUS FUEGO ERP · Espacio de nombres de la capa de lógica
   En la versión HTML todo vivía en window.DF. En React la lógica (formatos,
   etiquetas, validación y servicios de datos) se conservó tal cual, pero
   ahora cada archivo es un módulo ES que importa este objeto en lugar de
   leerlo de window: nada queda en el ámbito global.
   Los componentes de React importan lo que necesitan desde nucleo/index.js.
   ========================================================================= */
const DF = {};

export default DF;
