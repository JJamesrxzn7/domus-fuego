# Especificación Técnica: Adaptación de Esquema Comercial a ERP Gastronómico (DOMUS FUEGO)

## 1. Contexto del Proyecto
El objetivo es adaptar un modelo de datos comercial estándar (**MER CIV v4.1**: Módulos de Compras, Inventarios y Ventas) para gestionar **DOMUS FUEGO**, un restaurante gourmet (*Parrilla, Steakhouse & BBQ*) en Ecuador, especializado en cortes de carne importados (Argentina y Uruguay), parrilladas, hamburguesas, alitas, bebidas y coctelería de autor.

### El Problema Arquitectónico Original
El esquema comercial base asume una relación **1:1** entre lo que se compra, se almacena y se vende (todo gira en torno a una única tabla `PRODUCTOS`). En un restaurante esto solo aplica para productos de reventa directa (aguas selladas, gaseosas, cervezas individuales), pero falla para platos y cócteles que requieren transformación de materia prima.

### La Solución Arquitectónica
**Desacoplar la materia prima del catálogo de venta:**
* **Compras e Inventarios** gestionan **`INSUMOS`** (ingredientes y materia prima).
* **Ventas** gestiona **`PRODUCTOS_MENU`** (platos, cortes, cócteles y combos).
* La tabla **`RECETAS`** actúa como puente ($N:M$) que define el escandallo y el descuento automático de inventario al momento de la venta.
* Los productos de reventa directa (ej. *Pilsener litro*, *Agua mineral*) y los combos (ej. *3 Club de litro*) se integran bajo la misma lógica usando una receta simple `1:1` o `1:3`.

---

## 2. Esquema de Base de Datos Actualizado

> **Nota sobre integridad y auditoría:** Mantener la convención del esquema base de **no eliminar registros físicamente** (usar campos `ESTADO_*` como `ACT`, `INA`, `ABI`, `APR`, `ANU`, `PEN`, `REC`, `ENT`).

### A. Nuevas Tablas (Núcleo Gastronómico)

#### 1. `INSUMOS` (Materia Prima e Ingredientes)
Reemplaza a `PRODUCTOS` en Compras, Recepciones y Ajustes.
* `id_Insumo` (PK, `char(7)`)
* `ins_Descripcion` (`varchar(60)`) — Ej: *Picaña Uruguaya*, *Tequila Blanco*, *Pulpa de maracuyá*, *Pilsener 1L*.
* `id_UM_Base` (FK -> `UNIDADES_MEDIDAS`) — Unidad mínima en la que se controla el stock y se formulan recetas (`GR`, `ML`, `UNI`).
* `ins_Costo_Promedio` (`decimal(10,4)`) — Costo por unidad base.
* `ins_Stock_Minimo` (`decimal(10,2)`)
* `ins_Stock_Actual` (`decimal(10,2)`) — Suma sincronizada de los lotes activos.
* `ins_Es_Perecedero` (`boolean`) — Indica si requiere control estricto de caducidad (FEFO).
* `ins_Es_Subreceta` (`boolean`) — `TRUE` para preparaciones previas en lote (ej. *Guacamole*, *Pico de gallo*, *Sirope simple*, *Salsa de champiñón*).
* `ESTADO_INS` (`char(3)`) — `ACT` / `INA`.

#### 2. `CONVERSIONES_UM` (Puente de Unidades de Medida)
Resuelve la compra en una unidad (ej. `KG`, `BOT`, `CAJ`) y el consumo en receta en otra (`GR`, `ML`, `OZ`).
* `id_Conversion` (PK, `char(7)`)
* `id_Insumo` (FK -> `INSUMOS`)
* `id_UM_Origen` (FK -> `UNIDADES_MEDIDAS`) — Ej: `BOT` (Botella de Tequila).
* `id_UM_Destino` (FK -> `UNIDADES_MEDIDAS`) — Ej: `ML` (Unidad base del insumo).
* `factor_conversion` (`decimal(10,4)`) — Ej: `750.0000` (1 botella = 750 ml).

#### 3. `LOTES_INSUMOS` (Control de Caducidad y Metodología FEFO)
**Regla crítica:** En restaurantes **NO se usa LIFO** para perecederos; se debe implementar **FEFO (*First Expired, First Out*)**.
* `id_Lote` (PK, `char(7)`)
* `id_Insumo` (FK -> `INSUMOS`)
* `id_Recibo` (FK -> `RECEPCIONES`) — Trazabilidad de origen.
* `lot_Codigo_Proveedor` (`varchar(30)`) — Lote de fábrica o importación (clave para cortes uruguayos/argentinos).
* `lot_Fecha_Ingreso` (`date`)
* `lot_Fecha_Caducidad` (`date`) — Campo principal de ordenamiento para egresos.
* `lot_Qty_Inicial` (`decimal(10,2)`) — En `id_UM_Base`.
* `lot_Qty_Disponible` (`decimal(10,2)`) — En `id_UM_Base`.
* `lot_Costo_Unitario` (`decimal(10,4)`) — Costo real de ese lote en `id_UM_Base`.
* `ESTADO_LOT` (`char(3)`) — `ACT` (Activo), `AGO` (Agotado), `CAD` (Caducado/Dado de baja).

#### 4. `RECETAS` (Escandallo)
Relación $N:M$ entre `PRODUCTOS_MENU` e `INSUMOS`.
* `id_Receta` (PK, `char(7)`)
* `id_Producto` (FK -> `PRODUCTOS_MENU`)
* `id_Insumo` (FK -> `INSUMOS`)
* `rec_Cantidad` (`decimal(10,2)`) — Cantidad neta en `id_UM_Base` (ej. `250` gr de Picaña, `60` ml de Tequila).
* `rec_Porcentaje_Merma` (`decimal(5,2)`) — Merma técnica esperada en preparación/limpieza (ej. `10.00` para grasa/limpieza de carne).
* `rec_Instrucciones` (`varchar(150)`) — Notas de barra/cocina (ej. *"Shaker con hielo"*, *"Término solicitado"*).

---

### B. Tablas Modificadas del Esquema Original

| Tabla Original | Nuevo Nombre / Rol | Cambios Principales |
| :--- | :--- | :--- |
| `PRODUCTOS` | **`PRODUCTOS_MENU`** | Se eliminan columnas de stock (`Saldo_Inicial`, `Ingresos`, `Egresos`, `Ajustes`, `Saldo_Final`). Se agregan `pro_Categoria` (*Cortes Uruguayos*, *Parrilladas*, *Cócteles*, *Cervezas*, etc.), `pro_Costo_Receta` (calculado), `pro_Precio_Venta` y `pro_Requiere_Preparacion` (`boolean`). |
| `PROXOC` | **`INSXOC`** | Reemplaza `id_Producto` por `id_Insumo`. Agrega `id_UM_Compra` (FK -> `UNIDADES_MEDIDAS`). |
| `PROXREC` | **`INSXREC`** | Reemplaza `id_Producto` por `id_Insumo`. Al aprobarse (`REC`), dispara la conversión de unidades y crea registros en `LOTES_INSUMOS`. |
| `AJUSTES` / `PROXAJU` | **`AJUSTES` / `INSXAJU`** | Reemplaza `id_Producto` por `id_Insumo` y agrega `id_Lote` (FK -> `LOTES_INSUMOS`). Agrega `aju_Tipo_Motivo` (`CADUCIDAD`, `MERMA_COCINA`, `MERMA_PORCIONAMIENTO`, `DAÑO`, `ROBO`, `CONTEO`). |
| `ENTREGAS` / `PROXENT` | **Comandas / Despacho** | Mantiene su vínculo con `FACTURAS` y `PRODUCTOS_MENU`, pero opera como orden de preparación para Cocina/Barra. |

### C. Tablas que se Mantienen sin Cambios Estructurales
* `PROVEEDORES`, `CIUDADES`, `COMPRAS` (Cabecera)
* `UNIDADES_MEDIDAS`
* `CLIENTES`, `FACTURAS` (Cabecera), `PROXFAC` (Detalle de venta apuntando a `PRODUCTOS_MENU`)

---

## 3. Reglas de Negocio y Flujos Transaccionales

### 1. Flujo de Compra y Recepción (Ingreso a Inventario)
1. Se crea una Orden de Compra (`COMPRAS` + `INSXOC`) solicitando insumos en su unidad de compra (ej. `10 KG` de Picaña o `12 BOT` de Tequila).
2. Al aprobarse (`APR`), se genera una recepción pendiente (`PEN`) y el asiento contable correspondiente.
3. Cuando Bodega valida la recepción (`REC`), el sistema busca el `factor_conversion` en `CONVERSIONES_UM`:
   $$\text{Cantidad\_Base} = \text{Cantidad\_Recibida} \times \text{factor\_conversion}$$
4. Se inserta un nuevo registro en `LOTES_INSUMOS` con su `lot_Fecha_Caducidad` y se incrementa `INSUMOS.ins_Stock_Actual`.

### 2. Flujo de Venta y Descuento FEFO (Egreso de Inventario)
1. Se registra una `FACTURA` (`PROXFAC`) con ítems de `PRODUCTOS_MENU` (ej. *2 Picañas 250g*, *1 Margarita*).
2. Al aprobarse la venta (`APR`) / enviarse a cocina (`ENTREGAS`), el sistema consulta `RECETAS` para cada producto vendido.
3. Por cada insumo requerido, calcula el consumo total (incluyendo merma si aplica) y descuenta de `LOTES_INSUMOS` siguiendo **FEFO**:
   * Ordenar lotes del insumo con `lot_Qty_Disponible > 0` y `ESTADO_LOT = 'ACT'` por `lot_Fecha_Caducidad ASC`.
   * Descontar del lote más próximo a vencer; si no alcanza, consumir el remanente del siguiente lote en orden.
   * Si un lote llega a `0`, actualizar su estado a `AGO`.
   * Actualizar `INSUMOS.ins_Stock_Actual`.

### 3. Flujo de Mermas, Caducidad y Ajustes
* Cuando un ingrediente se pudre, caduca o se pierde en porcionamiento de carnes, se crea un `AJUSTE` (`INSXAJU`) referenciando el `id_Lote` específico con cantidad negativa.
* Al aprobarse (`APR`), se descuenta de `LOTES_INSUMOS` y `INSUMOS`, y se genera el asiento contable de **Pérdida por Deterioro/Merma de Inventario (DEBE)** contra **Inventario (HABER)**.

### 4. Cálculo de Costo de Receta y Precio de Venta
El sistema debe calcular dinámicamente el costo teórico de cada plato (`pro_Costo_Receta`) sumando sus ingredientes en `RECETAS`:

$$C_R = \sum \left( \text{rec\_Cantidad} \times \left(1 + \frac{\text{rec\_Porcentaje\_Merma}}{100}\right) \times \text{ins\_Costo\_Promedio} \right)$$

Para sugerir el **Precio de Venta (antes de IVA)** se aplica el *Food Cost* objetivo por categoría:
$$\text{Precio\_Sugerido} = \frac{C_R}{\text{Food\_Cost\_Objetivo}}$$

* **Estándares de referencia para DOMUS FUEGO:**
  * Cortes importados / Premium: `32% - 38%` ($0.32 - 0.38$).
  * Parrilladas, hamburguesas, alitas, nachos: `25% - 30%` ($0.25 - 0.30$).
  * Cócteles, limonadas y jugos naturales: `18% - 25%` ($0.18 - 0.25$).

---

## 4. Consideraciones Especiales para el Desarrollo
* **Guarniciones a elección:** En *Cortes Uruguayos*, *Parrilladas* y *Asados*, el cliente elige tipo de papa (*Fritas, Asadas, Cocinadas*). Se recomienda soportar modificadores de comanda o asociar el insumo base *Papa* en gramos y sumar *Aceite* solo cuando se seleccione la opción *Fritas*.
* **Sub-recetas:** Permitir órdenes internas de producción donde la cocina consume insumos básicos (ej. aguacate, limón, cilantro) para generar un nuevo lote de un insumo marcado con `ins_Es_Subreceta = TRUE` (ej. *Guacamole*), el cual luego es consumido por los platos finales.
* **Control de Concurrencia:** Las deducciones FEFO en `LOTES_INSUMOS` deben ejecutarse dentro de transacciones ACID (con bloqueo pesimista o `SELECT ... FOR UPDATE`) para evitar saldos negativos cuando múltiples mesas facturan simultáneamente.