/* =========================================================================
   Marco común de las pantallas sin sesión (ingresar y crear cuenta):
   foto con la marca a la izquierda y el panel con el contenido a la derecha.
   En móvil la foto se oculta y el logo aparece arriba del panel.
   ========================================================================= */
import { recurso } from './Icono.jsx';

export default function MarcoIngreso({ children }) {
  const logo = recurso('img/marca/logo-blanco.png');
  return (
    <div className="login">
      <div className="login__imagen" aria-hidden="true">
        <div className="login__marca">
          <img src={logo} alt="" width="600" height="240" />
          <p>Parrilla, bar y buena mesa. Aquí se administra todo lo que pasa detrás del fuego.</p>
        </div>
      </div>

      <main className="login__panel" id="contenido">
        <div className="login__caja">
          <img className="login__logo-movil" src={logo} alt="Domus Fuego" width="600" height="240" />
          {children}
        </div>
      </main>
    </div>
  );
}
