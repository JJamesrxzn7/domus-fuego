DELIMITER //

/* ============================================================
   MÓDULO: VENTAS Y ENTREGAS
   ============================================================ */

-- Validación de stock antes de vender
DROP TRIGGER IF EXISTS TRG_BEFORE_INSERT_PROxFAC//
CREATE TRIGGER TRG_BEFORE_INSERT_PROxFAC
BEFORE INSERT ON PROxFAC
FOR EACH ROW
BEGIN
    DECLARE v_stock_actual INT;
    SELECT pro_Saldo_Final INTO v_stock_actual FROM PRODUCTOS WHERE id_Producto = NEW.id_Producto;
    IF v_stock_actual < NEW.pxf_Cantidad THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: Stock insuficiente en bodega para realizar esta venta.';
    END IF;
END //

-- Actualización automática de totales en factura y egresos parciales
DROP TRIGGER IF EXISTS TRG_AFTER_INSERT_PROxFAC//
CREATE TRIGGER TRG_AFTER_INSERT_PROxFAC
AFTER INSERT ON PROxFAC
FOR EACH ROW
BEGIN
    -- Descuenta inventario
    UPDATE PRODUCTOS
    SET pro_Qty_Egresos = pro_Qty_Egresos + NEW.pxf_Cantidad,
        pro_Saldo_Final = pro_Saldo_Final - NEW.pxf_Cantidad
    WHERE id_Producto = NEW.id_Producto;

    -- Recalcula los totales de la cabecera respetando el descuento (Subtotal - Descuento)
    UPDATE FACTURAS
    SET fac_Subtotal = fac_Subtotal + NEW.pxf_Subtotal,
        fac_IVA = (fac_Subtotal - fac_Descuento) * 0.15,
        fac_Total = (fac_Subtotal - fac_Descuento) + ((fac_Subtotal - fac_Descuento) * 0.15)
    WHERE id_Factura = NEW.id_Factura;
END //

-- Automatización al aprobar una venta (Genera entrega y asiento)
DROP TRIGGER IF EXISTS TRG_FAC_APR//
CREATE TRIGGER TRG_FAC_APR
AFTER UPDATE ON FACTURAS
FOR EACH ROW
BEGIN
    IF OLD.ESTADO_FAC = 'ABI' AND NEW.ESTADO_FAC = 'APR' THEN
        INSERT INTO ENTREGAS (id_Entrega, id_Factura, ent_Descripcion, ent_FechaHora, ent_Num_Produc, ESTADO_ENT) 
        VALUES (CONCAT('E-', RIGHT(NEW.id_Factura, 8)), NEW.id_Factura, 'Despacho por Venta Aprobada', NOW(), 0, 'PEN');
        
        INSERT INTO ASIENTOS (id_Asiento, asi_Descripcion, asi_Total_Debe, asi_Total_Haber, asi_FechaHora, USER_ID, ESTADO_ASI) 
        VALUES (CONCAT('ASI-', RIGHT(NEW.id_Factura, 8)), CONCAT('Ingreso por Factura: ', NEW.id_Factura), NEW.fac_Total, NEW.fac_Total, NOW(), 'SYS-AUTO', 'PEN');
    END IF;
END //

-- Descuento definitivo de inventario al despachar
DROP TRIGGER IF EXISTS TRG_ENT_CONF//
CREATE TRIGGER TRG_ENT_CONF
AFTER UPDATE ON ENTREGAS
FOR EACH ROW
BEGIN
    IF OLD.ESTADO_ENT = 'PEN' AND NEW.ESTADO_ENT = 'ENT' THEN
        UPDATE PRODUCTOS P
        INNER JOIN PROxENT PE ON P.id_Producto = PE.id_Producto
        SET P.pro_Qty_Egresos = P.pro_Qty_Egresos + PE.pxe_Qty_Entregada,
            P.pro_Saldo_Final = P.pro_Saldo_Final - PE.pxe_Qty_Entregada
        WHERE PE.id_Entrega = NEW.id_Entrega;
    END IF;
END //

/* ============================================================
   MÓDULO: COMPRAS Y RECEPCIONES
   ============================================================ */

-- Automatización al aprobar una orden de compra
DROP TRIGGER IF EXISTS TRG_COMPRA_APR//
CREATE TRIGGER TRG_COMPRA_APR
AFTER UPDATE ON COMPRAS
FOR EACH ROW
BEGIN
    DECLARE v_id_asiento CHAR(10);
    IF OLD.ESTADO_OC = 'ABI' AND NEW.ESTADO_OC = 'APR' THEN
        -- 1. Genera la recepción pendiente para Bodegas
        INSERT INTO RECEPCIONES (id_Recibo, id_Compra, rec_Descripcion, rec_FechaHora, rec_Num_Produc, ESTADO_REC) 
        VALUES (CONCAT('REC-', RIGHT(NEW.id_Compra, 6)), NEW.id_Compra, 'Recepción automática OC', NOW(), 0, 'PEN');
        
        -- 2. Genera el Asiento Contable
        SET v_id_asiento = CONCAT('AS-', RIGHT(NEW.id_Compra, 7));
        
        -- Cabecera
        INSERT INTO ASIENTOS (id_Asiento, asi_Descripcion, asi_Total_Debe, asi_Total_Haber, asi_FechaHora, USER_ID, ESTADO_ASI) 
        VALUES (v_id_asiento, CONCAT('Compra OC: ', NEW.id_Compra), NEW.oc_Total, NEW.oc_Total, NOW(), 'SYS-AUTO', 'PEN');
        
        -- Detalles (Reemplaza los códigos por los de tu Plan de Cuentas)
        -- DEBE: Ingreso de Inventario
        INSERT INTO CTAxASI (id_Asiento, id_Cuenta, id_CentroCosto, cxa_Debe, cxa_Haber, ESTADO_CXA) 
        VALUES (v_id_asiento, '1.1.03.01.01', NULL, NEW.oc_Subtotal, 0, 'ACT');
        
        -- DEBE: IVA en Compras
        INSERT INTO CTAxASI (id_Asiento, id_Cuenta, id_CentroCosto, cxa_Debe, cxa_Haber, ESTADO_CXA) 
        VALUES (v_id_asiento, '1.1.05.01.01', NULL, NEW.oc_IVA, 0, 'ACT');
        
        -- HABER: Proveedores por Pagar
        INSERT INTO CTAxASI (id_Asiento, id_Cuenta, id_CentroCosto, cxa_Debe, cxa_Haber, ESTADO_CXA) 
        VALUES (v_id_asiento, '2.1.03.01.01', NULL, 0, NEW.oc_Total, 'ACT');
    END IF;
END //

-- Ingreso de stock físico al recibir mercadería parcial
DROP TRIGGER IF EXISTS TRG_AFTER_INSERT_PROxREC//
CREATE TRIGGER TRG_AFTER_INSERT_PROxREC
AFTER INSERT ON PROxREC
FOR EACH ROW
BEGIN
    UPDATE PRODUCTOS
    SET pro_Qty_Ingresos = pro_Qty_Ingresos + NEW.pxr_Qty_Recibida,
        pro_Saldo_Final = pro_Saldo_Final + NEW.pxr_Qty_Recibida
    WHERE id_Producto = NEW.id_Producto;
END //

-- Ingreso definitivo de inventario recibido por lote
DROP TRIGGER IF EXISTS TRG_RECIBO_REC//
CREATE TRIGGER TRG_RECIBO_REC
AFTER UPDATE ON RECEPCIONES
FOR EACH ROW
BEGIN
    IF OLD.ESTADO_REC = 'PEN' AND NEW.ESTADO_REC = 'REC' THEN
        UPDATE PRODUCTOS P
        INNER JOIN PROxREC PR ON P.id_Producto = PR.id_Producto
        SET P.pro_Qty_Ingresos = P.pro_Qty_Ingresos + PR.pxr_Qty_Recibida,
            P.pro_Saldo_Final = P.pro_Saldo_Final + PR.pxr_Qty_Recibida
        WHERE PR.id_Recibo = NEW.id_Recibo;
    END IF;
END //

DROP TRIGGER IF EXISTS TRG_AFTER_INSERT_PROxOC//
CREATE TRIGGER TRG_AFTER_INSERT_PROxOC
AFTER INSERT ON PROxOC
FOR EACH ROW
BEGIN
    -- Suma el subtotal del nuevo producto a la cabecera y recalcula el IVA (15%) y Total
    UPDATE COMPRAS
    SET oc_Subtotal = oc_Subtotal + NEW.pxo_Subtotal,
        oc_IVA = (oc_Subtotal + NEW.pxo_Subtotal) * 0.15,
        oc_Total = (oc_Subtotal + NEW.pxo_Subtotal) * 1.15
    WHERE id_Compra = NEW.id_Compra;
END //

/* ============================================================
   MÓDULO: AJUSTES E INVENTARIO GENERAL
   ============================================================ */

-- Automatización de ajuste de inventario aprobado
DROP TRIGGER IF EXISTS TRG_AJUSTE_APR//
CREATE TRIGGER TRG_AJUSTE_APR
AFTER UPDATE ON AJUSTES
FOR EACH ROW
BEGIN
    DECLARE v_valor_perdida NUMERIC(7,2);
    IF OLD.ESTADO_AJU = 'ABI' AND NEW.ESTADO_AJU = 'APR' THEN
        UPDATE PRODUCTOS P
        INNER JOIN PROxAJU PA ON P.id_Producto = PA.id_Producto
        SET P.pro_Qty_Ajustes = P.pro_Qty_Ajustes + PA.pxa_Cantidad,
            P.pro_Saldo_Final = P.pro_Saldo_Final + PA.pxa_Cantidad
        WHERE PA.id_Ajuste = NEW.id_Ajuste;

        SELECT IFNULL(SUM(ABS(PA.pxa_Cantidad) * P.pro_Valor_Compra), 0) INTO v_valor_perdida
        FROM PROxAJU PA
        INNER JOIN PRODUCTOS P ON PA.id_Producto = P.id_Producto
        WHERE PA.id_Ajuste = NEW.id_Ajuste;

        INSERT INTO ASIENTOS (id_Asiento, asi_Descripcion, asi_Total_Debe, asi_Total_Haber, asi_FechaHora, USER_ID, ESTADO_ASI) 
        VALUES (CONCAT('ASI-AJ-', RIGHT(NEW.id_Ajuste, 5)), CONCAT('Ajuste de Inventario: ', NEW.id_Ajuste), v_valor_perdida, v_valor_perdida, NOW(), 'SYS-AUTO', 'PEN');
    END IF;
END //

/* ============================================================
   MÓDULO: TALENTO HUMANO (NÓMINA)
   ============================================================ */

-- 4. Rol de Pagos Aprobado -> Generación de Asiento Contable Automático
DROP TRIGGER IF EXISTS TRG_PAGO_APR//
CREATE TRIGGER TRG_PAGO_APR
AFTER UPDATE ON PAGOS
FOR EACH ROW
BEGIN
    DECLARE v_total_sueldo NUMERIC(10,2); DECLARE v_total_bonos NUMERIC(10,2);
    DECLARE v_total_desc NUMERIC(10,2);   DECLARE v_total_neto NUMERIC(10,2);
    DECLARE v_total_nomina NUMERIC(10,2); DECLARE v_id_asiento CHAR(10);

    -- Si el rol de pagos pasa de Abierto a Aprobado, se genera la contabilidad
    IF OLD.ESTADO_PAG = 'ABI' AND NEW.ESTADO_PAG = 'APR' THEN
        SET v_id_asiento = CONCAT('AS-', RIGHT(NEW.id_Pago, 7));

        -- Resumen de todos los empleados en ese rol de pago
        SELECT IFNULL(SUM(pxe_Sueldo), 0), IFNULL(SUM(pxe_Bonificaciones), 0), 
               IFNULL(SUM(pxe_Descuentos), 0), IFNULL(SUM(pxe_Valor_Neto), 0)
        INTO v_total_sueldo, v_total_bonos, v_total_desc, v_total_neto
        FROM PAGxEMP WHERE id_Pago = NEW.id_Pago;

        -- El gasto contable es el sueldo bruto (Sueldos + Bonos)
        SET v_total_nomina = v_total_sueldo + v_total_bonos;

        -- Inserción en ASIENTOS (Cabecera contable)
        INSERT INTO ASIENTOS (id_Asiento, asi_Descripcion, asi_Total_Debe, asi_Total_Haber, asi_FechaHora, USER_ID, ESTADO_ASI) 
        VALUES (v_id_asiento, CONCAT('Nómina ', NEW.id_Pago), v_total_nomina, v_total_nomina, NOW(), 'SYS-AUTO', 'PEN');

        -- Inserción en CTAxASI (Detalle contable aplicando la partida doble)
        INSERT INTO CTAxASI (id_Asiento, id_Cuenta, cxa_Debe, cxa_Haber, ESTADO_CXA) VALUES (v_id_asiento, 'CTA-GASTO', v_total_nomina, 0, 'ACT');
        INSERT INTO CTAxASI (id_Asiento, id_Cuenta, cxa_Debe, cxa_Haber, ESTADO_CXA) VALUES (v_id_asiento, 'CTA-PASIV', 0, v_total_desc, 'ACT');
        INSERT INTO CTAxASI (id_Asiento, id_Cuenta, cxa_Debe, cxa_Haber, ESTADO_CXA) VALUES (v_id_asiento, 'CTA-BANCO', 0, v_total_neto, 'ACT');
    END IF;
END //

DELIMITER ;

-- AUDITORIA CRUD COMPLETA: triggers por tabla
-- Requiere MySQL 5.7.2+ o MariaDB 10.2.3+ para triggers multiples por evento.
-- Ejecutar despues de Script-Creacion-Tablas.sql y Script-Constrains-Tablas.sql.
-- Para SQL manual, definir SET @auditoria_usuario = 'ID_USUARIO';
DELIMITER //
DROP TRIGGER IF EXISTS TRG_AFTER_UPDATE_PRODUCTOS_PRECIO//
DROP TRIGGER IF EXISTS TRG_AUDITORIA_SUELDOS//
DROP TRIGGER IF EXISTS TRG_AUD_CIUDADES_AI//
CREATE TRIGGER TRG_AUD_CIUDADES_AI AFTER INSERT ON CIUDADES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CIUDADES', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Ciudad', NEW.id_Ciudad, 'ciu_Descripcion', NEW.ciu_Descripcion, 'ciu_Provincia', NEW.ciu_Provincia, 'ciu_Region', NEW.ciu_Region))//
DROP TRIGGER IF EXISTS TRG_AUD_CIUDADES_AU//
CREATE TRIGGER TRG_AUD_CIUDADES_AU AFTER UPDATE ON CIUDADES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CIUDADES', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Ciudad', OLD.id_Ciudad, 'ciu_Descripcion', OLD.ciu_Descripcion, 'ciu_Provincia', OLD.ciu_Provincia, 'ciu_Region', OLD.ciu_Region), JSON_OBJECT('id_Ciudad', NEW.id_Ciudad, 'ciu_Descripcion', NEW.ciu_Descripcion, 'ciu_Provincia', NEW.ciu_Provincia, 'ciu_Region', NEW.ciu_Region))//
DROP TRIGGER IF EXISTS TRG_AUD_CIUDADES_AD//
CREATE TRIGGER TRG_AUD_CIUDADES_AD AFTER DELETE ON CIUDADES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CIUDADES', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Ciudad', OLD.id_Ciudad, 'ciu_Descripcion', OLD.ciu_Descripcion, 'ciu_Provincia', OLD.ciu_Provincia, 'ciu_Region', OLD.ciu_Region), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_PROVEEDORES_AI//
CREATE TRIGGER TRG_AUD_PROVEEDORES_AI AFTER INSERT ON PROVEEDORES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROVEEDORES', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Proveedor', NEW.id_Proveedor, 'prv_Nombre', NEW.prv_Nombre, 'prv_RUC_CED', NEW.prv_RUC_CED, 'prv_Telefono', NEW.prv_Telefono, 'prv_Mail', NEW.prv_Mail, 'id_Ciudad', NEW.id_Ciudad, 'prv_Celular', NEW.prv_Celular, 'prv_Direccion', NEW.prv_Direccion, 'ESTADO_PRV', NEW.ESTADO_PRV))//
DROP TRIGGER IF EXISTS TRG_AUD_PROVEEDORES_AU//
CREATE TRIGGER TRG_AUD_PROVEEDORES_AU AFTER UPDATE ON PROVEEDORES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROVEEDORES', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Proveedor', OLD.id_Proveedor, 'prv_Nombre', OLD.prv_Nombre, 'prv_RUC_CED', OLD.prv_RUC_CED, 'prv_Telefono', OLD.prv_Telefono, 'prv_Mail', OLD.prv_Mail, 'id_Ciudad', OLD.id_Ciudad, 'prv_Celular', OLD.prv_Celular, 'prv_Direccion', OLD.prv_Direccion, 'ESTADO_PRV', OLD.ESTADO_PRV), JSON_OBJECT('id_Proveedor', NEW.id_Proveedor, 'prv_Nombre', NEW.prv_Nombre, 'prv_RUC_CED', NEW.prv_RUC_CED, 'prv_Telefono', NEW.prv_Telefono, 'prv_Mail', NEW.prv_Mail, 'id_Ciudad', NEW.id_Ciudad, 'prv_Celular', NEW.prv_Celular, 'prv_Direccion', NEW.prv_Direccion, 'ESTADO_PRV', NEW.ESTADO_PRV))//
DROP TRIGGER IF EXISTS TRG_AUD_PROVEEDORES_AD//
CREATE TRIGGER TRG_AUD_PROVEEDORES_AD AFTER DELETE ON PROVEEDORES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROVEEDORES', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Proveedor', OLD.id_Proveedor, 'prv_Nombre', OLD.prv_Nombre, 'prv_RUC_CED', OLD.prv_RUC_CED, 'prv_Telefono', OLD.prv_Telefono, 'prv_Mail', OLD.prv_Mail, 'id_Ciudad', OLD.id_Ciudad, 'prv_Celular', OLD.prv_Celular, 'prv_Direccion', OLD.prv_Direccion, 'ESTADO_PRV', OLD.ESTADO_PRV), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_COMPRAS_AI//
CREATE TRIGGER TRG_AUD_COMPRAS_AI AFTER INSERT ON COMPRAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'COMPRAS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Compra', NEW.id_Compra, 'id_Proveedor', NEW.id_Proveedor, 'oc_Fecha', NEW.oc_Fecha, 'oc_FechaEntrega', NEW.oc_FechaEntrega, 'oc_Subtotal', NEW.oc_Subtotal, 'oc_IVA', NEW.oc_IVA, 'oc_Total', NEW.oc_Total, 'ESTADO_OC', NEW.ESTADO_OC))//
DROP TRIGGER IF EXISTS TRG_AUD_COMPRAS_AU//
CREATE TRIGGER TRG_AUD_COMPRAS_AU AFTER UPDATE ON COMPRAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'COMPRAS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Compra', OLD.id_Compra, 'id_Proveedor', OLD.id_Proveedor, 'oc_Fecha', OLD.oc_Fecha, 'oc_FechaEntrega', OLD.oc_FechaEntrega, 'oc_Subtotal', OLD.oc_Subtotal, 'oc_IVA', OLD.oc_IVA, 'oc_Total', OLD.oc_Total, 'ESTADO_OC', OLD.ESTADO_OC), JSON_OBJECT('id_Compra', NEW.id_Compra, 'id_Proveedor', NEW.id_Proveedor, 'oc_Fecha', NEW.oc_Fecha, 'oc_FechaEntrega', NEW.oc_FechaEntrega, 'oc_Subtotal', NEW.oc_Subtotal, 'oc_IVA', NEW.oc_IVA, 'oc_Total', NEW.oc_Total, 'ESTADO_OC', NEW.ESTADO_OC))//
DROP TRIGGER IF EXISTS TRG_AUD_COMPRAS_AD//
CREATE TRIGGER TRG_AUD_COMPRAS_AD AFTER DELETE ON COMPRAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'COMPRAS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Compra', OLD.id_Compra, 'id_Proveedor', OLD.id_Proveedor, 'oc_Fecha', OLD.oc_Fecha, 'oc_FechaEntrega', OLD.oc_FechaEntrega, 'oc_Subtotal', OLD.oc_Subtotal, 'oc_IVA', OLD.oc_IVA, 'oc_Total', OLD.oc_Total, 'ESTADO_OC', OLD.ESTADO_OC), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_RECEPCIONES_AI//
CREATE TRIGGER TRG_AUD_RECEPCIONES_AI AFTER INSERT ON RECEPCIONES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'RECEPCIONES', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Recibo', NEW.id_Recibo, 'id_Compra', NEW.id_Compra, 'rec_Descripcion', NEW.rec_Descripcion, 'rec_FechaHora', NEW.rec_FechaHora, 'rec_Num_Produc', NEW.rec_Num_Produc, 'ESTADO_REC', NEW.ESTADO_REC))//
DROP TRIGGER IF EXISTS TRG_AUD_RECEPCIONES_AU//
CREATE TRIGGER TRG_AUD_RECEPCIONES_AU AFTER UPDATE ON RECEPCIONES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'RECEPCIONES', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Recibo', OLD.id_Recibo, 'id_Compra', OLD.id_Compra, 'rec_Descripcion', OLD.rec_Descripcion, 'rec_FechaHora', OLD.rec_FechaHora, 'rec_Num_Produc', OLD.rec_Num_Produc, 'ESTADO_REC', OLD.ESTADO_REC), JSON_OBJECT('id_Recibo', NEW.id_Recibo, 'id_Compra', NEW.id_Compra, 'rec_Descripcion', NEW.rec_Descripcion, 'rec_FechaHora', NEW.rec_FechaHora, 'rec_Num_Produc', NEW.rec_Num_Produc, 'ESTADO_REC', NEW.ESTADO_REC))//
DROP TRIGGER IF EXISTS TRG_AUD_RECEPCIONES_AD//
CREATE TRIGGER TRG_AUD_RECEPCIONES_AD AFTER DELETE ON RECEPCIONES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'RECEPCIONES', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Recibo', OLD.id_Recibo, 'id_Compra', OLD.id_Compra, 'rec_Descripcion', OLD.rec_Descripcion, 'rec_FechaHora', OLD.rec_FechaHora, 'rec_Num_Produc', OLD.rec_Num_Produc, 'ESTADO_REC', OLD.ESTADO_REC), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_UNIDADES_MEDIDAS_AI//
CREATE TRIGGER TRG_AUD_UNIDADES_MEDIDAS_AI AFTER INSERT ON UNIDADES_MEDIDAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'UNIDADES_MEDIDAS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Unidad_Medida', NEW.id_Unidad_Medida, 'um_Descripcion', NEW.um_Descripcion, 'um_FactorConversion', NEW.um_FactorConversion))//
DROP TRIGGER IF EXISTS TRG_AUD_UNIDADES_MEDIDAS_AU//
CREATE TRIGGER TRG_AUD_UNIDADES_MEDIDAS_AU AFTER UPDATE ON UNIDADES_MEDIDAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'UNIDADES_MEDIDAS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Unidad_Medida', OLD.id_Unidad_Medida, 'um_Descripcion', OLD.um_Descripcion, 'um_FactorConversion', OLD.um_FactorConversion), JSON_OBJECT('id_Unidad_Medida', NEW.id_Unidad_Medida, 'um_Descripcion', NEW.um_Descripcion, 'um_FactorConversion', NEW.um_FactorConversion))//
DROP TRIGGER IF EXISTS TRG_AUD_UNIDADES_MEDIDAS_AD//
CREATE TRIGGER TRG_AUD_UNIDADES_MEDIDAS_AD AFTER DELETE ON UNIDADES_MEDIDAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'UNIDADES_MEDIDAS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Unidad_Medida', OLD.id_Unidad_Medida, 'um_Descripcion', OLD.um_Descripcion, 'um_FactorConversion', OLD.um_FactorConversion), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_PERCHAS_AI//
CREATE TRIGGER TRG_AUD_PERCHAS_AI AFTER INSERT ON PERCHAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PERCHAS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Percha', NEW.id_Percha, 'pch_Letra', NEW.pch_Letra, 'pch_Nivel', NEW.pch_Nivel, 'pch_Descripcion', NEW.pch_Descripcion, 'ESTADO_PCH', NEW.ESTADO_PCH))//
DROP TRIGGER IF EXISTS TRG_AUD_PERCHAS_AU//
CREATE TRIGGER TRG_AUD_PERCHAS_AU AFTER UPDATE ON PERCHAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PERCHAS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Percha', OLD.id_Percha, 'pch_Letra', OLD.pch_Letra, 'pch_Nivel', OLD.pch_Nivel, 'pch_Descripcion', OLD.pch_Descripcion, 'ESTADO_PCH', OLD.ESTADO_PCH), JSON_OBJECT('id_Percha', NEW.id_Percha, 'pch_Letra', NEW.pch_Letra, 'pch_Nivel', NEW.pch_Nivel, 'pch_Descripcion', NEW.pch_Descripcion, 'ESTADO_PCH', NEW.ESTADO_PCH))//
DROP TRIGGER IF EXISTS TRG_AUD_PERCHAS_AD//
CREATE TRIGGER TRG_AUD_PERCHAS_AD AFTER DELETE ON PERCHAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PERCHAS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Percha', OLD.id_Percha, 'pch_Letra', OLD.pch_Letra, 'pch_Nivel', OLD.pch_Nivel, 'pch_Descripcion', OLD.pch_Descripcion, 'ESTADO_PCH', OLD.ESTADO_PCH), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_CATEGORIAS_AI//
CREATE TRIGGER TRG_AUD_CATEGORIAS_AI AFTER INSERT ON CATEGORIAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CATEGORIAS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Categoria', NEW.id_Categoria, 'cat_Nombre', NEW.cat_Nombre, 'ESTADO_CAT', NEW.ESTADO_CAT))//
DROP TRIGGER IF EXISTS TRG_AUD_CATEGORIAS_AU//
CREATE TRIGGER TRG_AUD_CATEGORIAS_AU AFTER UPDATE ON CATEGORIAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CATEGORIAS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Categoria', OLD.id_Categoria, 'cat_Nombre', OLD.cat_Nombre, 'ESTADO_CAT', OLD.ESTADO_CAT), JSON_OBJECT('id_Categoria', NEW.id_Categoria, 'cat_Nombre', NEW.cat_Nombre, 'ESTADO_CAT', NEW.ESTADO_CAT))//
DROP TRIGGER IF EXISTS TRG_AUD_CATEGORIAS_AD//
CREATE TRIGGER TRG_AUD_CATEGORIAS_AD AFTER DELETE ON CATEGORIAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CATEGORIAS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Categoria', OLD.id_Categoria, 'cat_Nombre', OLD.cat_Nombre, 'ESTADO_CAT', OLD.ESTADO_CAT), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_MARCAS_AI//
CREATE TRIGGER TRG_AUD_MARCAS_AI AFTER INSERT ON MARCAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'MARCAS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Marca', NEW.id_Marca, 'mar_Nombre', NEW.mar_Nombre, 'ESTADO_MAR', NEW.ESTADO_MAR))//
DROP TRIGGER IF EXISTS TRG_AUD_MARCAS_AU//
CREATE TRIGGER TRG_AUD_MARCAS_AU AFTER UPDATE ON MARCAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'MARCAS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Marca', OLD.id_Marca, 'mar_Nombre', OLD.mar_Nombre, 'ESTADO_MAR', OLD.ESTADO_MAR), JSON_OBJECT('id_Marca', NEW.id_Marca, 'mar_Nombre', NEW.mar_Nombre, 'ESTADO_MAR', NEW.ESTADO_MAR))//
DROP TRIGGER IF EXISTS TRG_AUD_MARCAS_AD//
CREATE TRIGGER TRG_AUD_MARCAS_AD AFTER DELETE ON MARCAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'MARCAS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Marca', OLD.id_Marca, 'mar_Nombre', OLD.mar_Nombre, 'ESTADO_MAR', OLD.ESTADO_MAR), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_PRODUCTOS_AI//
CREATE TRIGGER TRG_AUD_PRODUCTOS_AI AFTER INSERT ON PRODUCTOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PRODUCTOS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Producto', NEW.id_Producto, 'id_Percha', NEW.id_Percha, 'id_Categoria', NEW.id_Categoria, 'id_Marca', NEW.id_Marca, 'pro_Descripcion', NEW.pro_Descripcion, 'pro_UM_Compra', NEW.pro_UM_Compra, 'pro_UM_Venta', NEW.pro_UM_Venta, 'pro_Valor_Compra', NEW.pro_Valor_Compra, 'pro_Precio_Venta', NEW.pro_Precio_Venta, 'pro_Saldo_Inicial', NEW.pro_Saldo_Inicial, 'pro_Qty_Ingresos', NEW.pro_Qty_Ingresos, 'pro_Qty_Egresos', NEW.pro_Qty_Egresos, 'pro_Qty_Ajustes', NEW.pro_Qty_Ajustes, 'pro_Saldo_Final', NEW.pro_Saldo_Final, 'ESTADO_PROD', NEW.ESTADO_PROD))//
DROP TRIGGER IF EXISTS TRG_AUD_PRODUCTOS_AU//
CREATE TRIGGER TRG_AUD_PRODUCTOS_AU AFTER UPDATE ON PRODUCTOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PRODUCTOS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Producto', OLD.id_Producto, 'id_Percha', OLD.id_Percha, 'id_Categoria', OLD.id_Categoria, 'id_Marca', OLD.id_Marca, 'pro_Descripcion', OLD.pro_Descripcion, 'pro_UM_Compra', OLD.pro_UM_Compra, 'pro_UM_Venta', OLD.pro_UM_Venta, 'pro_Valor_Compra', OLD.pro_Valor_Compra, 'pro_Precio_Venta', OLD.pro_Precio_Venta, 'pro_Saldo_Inicial', OLD.pro_Saldo_Inicial, 'pro_Qty_Ingresos', OLD.pro_Qty_Ingresos, 'pro_Qty_Egresos', OLD.pro_Qty_Egresos, 'pro_Qty_Ajustes', OLD.pro_Qty_Ajustes, 'pro_Saldo_Final', OLD.pro_Saldo_Final, 'ESTADO_PROD', OLD.ESTADO_PROD), JSON_OBJECT('id_Producto', NEW.id_Producto, 'id_Percha', NEW.id_Percha, 'id_Categoria', NEW.id_Categoria, 'id_Marca', NEW.id_Marca, 'pro_Descripcion', NEW.pro_Descripcion, 'pro_UM_Compra', NEW.pro_UM_Compra, 'pro_UM_Venta', NEW.pro_UM_Venta, 'pro_Valor_Compra', NEW.pro_Valor_Compra, 'pro_Precio_Venta', NEW.pro_Precio_Venta, 'pro_Saldo_Inicial', NEW.pro_Saldo_Inicial, 'pro_Qty_Ingresos', NEW.pro_Qty_Ingresos, 'pro_Qty_Egresos', NEW.pro_Qty_Egresos, 'pro_Qty_Ajustes', NEW.pro_Qty_Ajustes, 'pro_Saldo_Final', NEW.pro_Saldo_Final, 'ESTADO_PROD', NEW.ESTADO_PROD))//
DROP TRIGGER IF EXISTS TRG_AUD_PRODUCTOS_AD//
CREATE TRIGGER TRG_AUD_PRODUCTOS_AD AFTER DELETE ON PRODUCTOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PRODUCTOS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Producto', OLD.id_Producto, 'id_Percha', OLD.id_Percha, 'id_Categoria', OLD.id_Categoria, 'id_Marca', OLD.id_Marca, 'pro_Descripcion', OLD.pro_Descripcion, 'pro_UM_Compra', OLD.pro_UM_Compra, 'pro_UM_Venta', OLD.pro_UM_Venta, 'pro_Valor_Compra', OLD.pro_Valor_Compra, 'pro_Precio_Venta', OLD.pro_Precio_Venta, 'pro_Saldo_Inicial', OLD.pro_Saldo_Inicial, 'pro_Qty_Ingresos', OLD.pro_Qty_Ingresos, 'pro_Qty_Egresos', OLD.pro_Qty_Egresos, 'pro_Qty_Ajustes', OLD.pro_Qty_Ajustes, 'pro_Saldo_Final', OLD.pro_Saldo_Final, 'ESTADO_PROD', OLD.ESTADO_PROD), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_PROxOC_AI//
CREATE TRIGGER TRG_AUD_PROxOC_AI AFTER INSERT ON PROxOC FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROxOC', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Compra', NEW.id_Compra, 'id_Producto', NEW.id_Producto, 'pxo_Cantidad', NEW.pxo_Cantidad, 'pxo_Valor', NEW.pxo_Valor, 'pxo_Subtotal', NEW.pxo_Subtotal, 'ESTADO_PxOC', NEW.ESTADO_PxOC))//
DROP TRIGGER IF EXISTS TRG_AUD_PROxOC_AU//
CREATE TRIGGER TRG_AUD_PROxOC_AU AFTER UPDATE ON PROxOC FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROxOC', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Compra', OLD.id_Compra, 'id_Producto', OLD.id_Producto, 'pxo_Cantidad', OLD.pxo_Cantidad, 'pxo_Valor', OLD.pxo_Valor, 'pxo_Subtotal', OLD.pxo_Subtotal, 'ESTADO_PxOC', OLD.ESTADO_PxOC), JSON_OBJECT('id_Compra', NEW.id_Compra, 'id_Producto', NEW.id_Producto, 'pxo_Cantidad', NEW.pxo_Cantidad, 'pxo_Valor', NEW.pxo_Valor, 'pxo_Subtotal', NEW.pxo_Subtotal, 'ESTADO_PxOC', NEW.ESTADO_PxOC))//
DROP TRIGGER IF EXISTS TRG_AUD_PROxOC_AD//
CREATE TRIGGER TRG_AUD_PROxOC_AD AFTER DELETE ON PROxOC FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROxOC', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Compra', OLD.id_Compra, 'id_Producto', OLD.id_Producto, 'pxo_Cantidad', OLD.pxo_Cantidad, 'pxo_Valor', OLD.pxo_Valor, 'pxo_Subtotal', OLD.pxo_Subtotal, 'ESTADO_PxOC', OLD.ESTADO_PxOC), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_PROxREC_AI//
CREATE TRIGGER TRG_AUD_PROxREC_AI AFTER INSERT ON PROxREC FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROxREC', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Recibo', NEW.id_Recibo, 'id_Producto', NEW.id_Producto, 'pxr_Cantidad', NEW.pxr_Cantidad, 'pxr_Qty_Recibida', NEW.pxr_Qty_Recibida, 'pxr_Motivo', NEW.pxr_Motivo, 'ESTADO_PxREC', NEW.ESTADO_PxREC))//
DROP TRIGGER IF EXISTS TRG_AUD_PROxREC_AU//
CREATE TRIGGER TRG_AUD_PROxREC_AU AFTER UPDATE ON PROxREC FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROxREC', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Recibo', OLD.id_Recibo, 'id_Producto', OLD.id_Producto, 'pxr_Cantidad', OLD.pxr_Cantidad, 'pxr_Qty_Recibida', OLD.pxr_Qty_Recibida, 'pxr_Motivo', OLD.pxr_Motivo, 'ESTADO_PxREC', OLD.ESTADO_PxREC), JSON_OBJECT('id_Recibo', NEW.id_Recibo, 'id_Producto', NEW.id_Producto, 'pxr_Cantidad', NEW.pxr_Cantidad, 'pxr_Qty_Recibida', NEW.pxr_Qty_Recibida, 'pxr_Motivo', NEW.pxr_Motivo, 'ESTADO_PxREC', NEW.ESTADO_PxREC))//
DROP TRIGGER IF EXISTS TRG_AUD_PROxREC_AD//
CREATE TRIGGER TRG_AUD_PROxREC_AD AFTER DELETE ON PROxREC FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROxREC', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Recibo', OLD.id_Recibo, 'id_Producto', OLD.id_Producto, 'pxr_Cantidad', OLD.pxr_Cantidad, 'pxr_Qty_Recibida', OLD.pxr_Qty_Recibida, 'pxr_Motivo', OLD.pxr_Motivo, 'ESTADO_PxREC', OLD.ESTADO_PxREC), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_AJUSTES_AI//
CREATE TRIGGER TRG_AUD_AJUSTES_AI AFTER INSERT ON AJUSTES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'AJUSTES', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Ajuste', NEW.id_Ajuste, 'id_Empleado', NEW.id_Empleado, 'aju_Descripcion', NEW.aju_Descripcion, 'aju_FechaHora', NEW.aju_FechaHora, 'aju_Num_Produc', NEW.aju_Num_Produc, 'ESTADO_AJU', NEW.ESTADO_AJU))//
DROP TRIGGER IF EXISTS TRG_AUD_AJUSTES_AU//
CREATE TRIGGER TRG_AUD_AJUSTES_AU AFTER UPDATE ON AJUSTES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'AJUSTES', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Ajuste', OLD.id_Ajuste, 'id_Empleado', OLD.id_Empleado, 'aju_Descripcion', OLD.aju_Descripcion, 'aju_FechaHora', OLD.aju_FechaHora, 'aju_Num_Produc', OLD.aju_Num_Produc, 'ESTADO_AJU', OLD.ESTADO_AJU), JSON_OBJECT('id_Ajuste', NEW.id_Ajuste, 'id_Empleado', NEW.id_Empleado, 'aju_Descripcion', NEW.aju_Descripcion, 'aju_FechaHora', NEW.aju_FechaHora, 'aju_Num_Produc', NEW.aju_Num_Produc, 'ESTADO_AJU', NEW.ESTADO_AJU))//
DROP TRIGGER IF EXISTS TRG_AUD_AJUSTES_AD//
CREATE TRIGGER TRG_AUD_AJUSTES_AD AFTER DELETE ON AJUSTES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'AJUSTES', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Ajuste', OLD.id_Ajuste, 'id_Empleado', OLD.id_Empleado, 'aju_Descripcion', OLD.aju_Descripcion, 'aju_FechaHora', OLD.aju_FechaHora, 'aju_Num_Produc', OLD.aju_Num_Produc, 'ESTADO_AJU', OLD.ESTADO_AJU), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_PROxAJU_AI//
CREATE TRIGGER TRG_AUD_PROxAJU_AI AFTER INSERT ON PROxAJU FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROxAJU', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Ajuste', NEW.id_Ajuste, 'id_Producto', NEW.id_Producto, 'pxa_Cantidad', NEW.pxa_Cantidad, 'pxa_Qty_Ajustada', NEW.pxa_Qty_Ajustada, 'ESTADO_PxAJU', NEW.ESTADO_PxAJU))//
DROP TRIGGER IF EXISTS TRG_AUD_PROxAJU_AU//
CREATE TRIGGER TRG_AUD_PROxAJU_AU AFTER UPDATE ON PROxAJU FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROxAJU', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Ajuste', OLD.id_Ajuste, 'id_Producto', OLD.id_Producto, 'pxa_Cantidad', OLD.pxa_Cantidad, 'pxa_Qty_Ajustada', OLD.pxa_Qty_Ajustada, 'ESTADO_PxAJU', OLD.ESTADO_PxAJU), JSON_OBJECT('id_Ajuste', NEW.id_Ajuste, 'id_Producto', NEW.id_Producto, 'pxa_Cantidad', NEW.pxa_Cantidad, 'pxa_Qty_Ajustada', NEW.pxa_Qty_Ajustada, 'ESTADO_PxAJU', NEW.ESTADO_PxAJU))//
DROP TRIGGER IF EXISTS TRG_AUD_PROxAJU_AD//
CREATE TRIGGER TRG_AUD_PROxAJU_AD AFTER DELETE ON PROxAJU FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROxAJU', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Ajuste', OLD.id_Ajuste, 'id_Producto', OLD.id_Producto, 'pxa_Cantidad', OLD.pxa_Cantidad, 'pxa_Qty_Ajustada', OLD.pxa_Qty_Ajustada, 'ESTADO_PxAJU', OLD.ESTADO_PxAJU), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_CLIENTES_AI//
CREATE TRIGGER TRG_AUD_CLIENTES_AI AFTER INSERT ON CLIENTES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CLIENTES', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Cliente', NEW.id_Cliente, 'cli_Nombre', NEW.cli_Nombre, 'cli_RUC_CED', NEW.cli_RUC_CED, 'cli_Telefono', NEW.cli_Telefono, 'cli_Mail', NEW.cli_Mail, 'id_Ciudad', NEW.id_Ciudad, 'cli_Celular', NEW.cli_Celular, 'cli_Direccion', NEW.cli_Direccion, 'cli_MontoMaxCredito', NEW.cli_MontoMaxCredito, 'cli_Descuento', NEW.cli_Descuento, 'ESTADO_CLI', NEW.ESTADO_CLI))//
DROP TRIGGER IF EXISTS TRG_AUD_CLIENTES_AU//
CREATE TRIGGER TRG_AUD_CLIENTES_AU AFTER UPDATE ON CLIENTES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CLIENTES', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Cliente', OLD.id_Cliente, 'cli_Nombre', OLD.cli_Nombre, 'cli_RUC_CED', OLD.cli_RUC_CED, 'cli_Telefono', OLD.cli_Telefono, 'cli_Mail', OLD.cli_Mail, 'id_Ciudad', OLD.id_Ciudad, 'cli_Celular', OLD.cli_Celular, 'cli_Direccion', OLD.cli_Direccion, 'cli_MontoMaxCredito', OLD.cli_MontoMaxCredito, 'cli_Descuento', OLD.cli_Descuento, 'ESTADO_CLI', OLD.ESTADO_CLI), JSON_OBJECT('id_Cliente', NEW.id_Cliente, 'cli_Nombre', NEW.cli_Nombre, 'cli_RUC_CED', NEW.cli_RUC_CED, 'cli_Telefono', NEW.cli_Telefono, 'cli_Mail', NEW.cli_Mail, 'id_Ciudad', NEW.id_Ciudad, 'cli_Celular', NEW.cli_Celular, 'cli_Direccion', NEW.cli_Direccion, 'cli_MontoMaxCredito', NEW.cli_MontoMaxCredito, 'cli_Descuento', NEW.cli_Descuento, 'ESTADO_CLI', NEW.ESTADO_CLI))//
DROP TRIGGER IF EXISTS TRG_AUD_CLIENTES_AD//
CREATE TRIGGER TRG_AUD_CLIENTES_AD AFTER DELETE ON CLIENTES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CLIENTES', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Cliente', OLD.id_Cliente, 'cli_Nombre', OLD.cli_Nombre, 'cli_RUC_CED', OLD.cli_RUC_CED, 'cli_Telefono', OLD.cli_Telefono, 'cli_Mail', OLD.cli_Mail, 'id_Ciudad', OLD.id_Ciudad, 'cli_Celular', OLD.cli_Celular, 'cli_Direccion', OLD.cli_Direccion, 'cli_MontoMaxCredito', OLD.cli_MontoMaxCredito, 'cli_Descuento', OLD.cli_Descuento, 'ESTADO_CLI', OLD.ESTADO_CLI), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_FACTURAS_AI//
CREATE TRIGGER TRG_AUD_FACTURAS_AI AFTER INSERT ON FACTURAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'FACTURAS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Factura', NEW.id_Factura, 'id_Cliente', NEW.id_Cliente, 'id_Empleado', NEW.id_Empleado, 'fac_Descripcion', NEW.fac_Descripcion, 'fac_Fecha', NEW.fac_Fecha, 'fac_Descuento', NEW.fac_Descuento, 'fac_Subtotal', NEW.fac_Subtotal, 'fac_IVA', NEW.fac_IVA, 'fac_FormaPago', NEW.fac_FormaPago, 'fac_Total', NEW.fac_Total, 'ESTADO_FAC', NEW.ESTADO_FAC))//
DROP TRIGGER IF EXISTS TRG_AUD_FACTURAS_AU//
CREATE TRIGGER TRG_AUD_FACTURAS_AU AFTER UPDATE ON FACTURAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'FACTURAS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Factura', OLD.id_Factura, 'id_Cliente', OLD.id_Cliente, 'id_Empleado', OLD.id_Empleado, 'fac_Descripcion', OLD.fac_Descripcion, 'fac_Fecha', OLD.fac_Fecha, 'fac_Descuento', OLD.fac_Descuento, 'fac_Subtotal', OLD.fac_Subtotal, 'fac_IVA', OLD.fac_IVA, 'fac_FormaPago', OLD.fac_FormaPago, 'fac_Total', OLD.fac_Total, 'ESTADO_FAC', OLD.ESTADO_FAC), JSON_OBJECT('id_Factura', NEW.id_Factura, 'id_Cliente', NEW.id_Cliente, 'id_Empleado', NEW.id_Empleado, 'fac_Descripcion', NEW.fac_Descripcion, 'fac_Fecha', NEW.fac_Fecha, 'fac_Descuento', NEW.fac_Descuento, 'fac_Subtotal', NEW.fac_Subtotal, 'fac_IVA', NEW.fac_IVA, 'fac_FormaPago', NEW.fac_FormaPago, 'fac_Total', NEW.fac_Total, 'ESTADO_FAC', NEW.ESTADO_FAC))//
DROP TRIGGER IF EXISTS TRG_AUD_FACTURAS_AD//
CREATE TRIGGER TRG_AUD_FACTURAS_AD AFTER DELETE ON FACTURAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'FACTURAS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Factura', OLD.id_Factura, 'id_Cliente', OLD.id_Cliente, 'id_Empleado', OLD.id_Empleado, 'fac_Descripcion', OLD.fac_Descripcion, 'fac_Fecha', OLD.fac_Fecha, 'fac_Descuento', OLD.fac_Descuento, 'fac_Subtotal', OLD.fac_Subtotal, 'fac_IVA', OLD.fac_IVA, 'fac_FormaPago', OLD.fac_FormaPago, 'fac_Total', OLD.fac_Total, 'ESTADO_FAC', OLD.ESTADO_FAC), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_PROxFAC_AI//
CREATE TRIGGER TRG_AUD_PROxFAC_AI AFTER INSERT ON PROxFAC FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROxFAC', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Factura', NEW.id_Factura, 'id_Producto', NEW.id_Producto, 'pxf_Cantidad', NEW.pxf_Cantidad, 'pxf_Precio', NEW.pxf_Precio, 'pxf_Subtotal', NEW.pxf_Subtotal, 'ESTADO_PxFAC', NEW.ESTADO_PxFAC))//
DROP TRIGGER IF EXISTS TRG_AUD_PROxFAC_AU//
CREATE TRIGGER TRG_AUD_PROxFAC_AU AFTER UPDATE ON PROxFAC FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROxFAC', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Factura', OLD.id_Factura, 'id_Producto', OLD.id_Producto, 'pxf_Cantidad', OLD.pxf_Cantidad, 'pxf_Precio', OLD.pxf_Precio, 'pxf_Subtotal', OLD.pxf_Subtotal, 'ESTADO_PxFAC', OLD.ESTADO_PxFAC), JSON_OBJECT('id_Factura', NEW.id_Factura, 'id_Producto', NEW.id_Producto, 'pxf_Cantidad', NEW.pxf_Cantidad, 'pxf_Precio', NEW.pxf_Precio, 'pxf_Subtotal', NEW.pxf_Subtotal, 'ESTADO_PxFAC', NEW.ESTADO_PxFAC))//
DROP TRIGGER IF EXISTS TRG_AUD_PROxFAC_AD//
CREATE TRIGGER TRG_AUD_PROxFAC_AD AFTER DELETE ON PROxFAC FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROxFAC', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Factura', OLD.id_Factura, 'id_Producto', OLD.id_Producto, 'pxf_Cantidad', OLD.pxf_Cantidad, 'pxf_Precio', OLD.pxf_Precio, 'pxf_Subtotal', OLD.pxf_Subtotal, 'ESTADO_PxFAC', OLD.ESTADO_PxFAC), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_ENTREGAS_AI//
CREATE TRIGGER TRG_AUD_ENTREGAS_AI AFTER INSERT ON ENTREGAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'ENTREGAS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Entrega', NEW.id_Entrega, 'id_Factura', NEW.id_Factura, 'ent_Descripcion', NEW.ent_Descripcion, 'ent_FechaHora', NEW.ent_FechaHora, 'ent_Num_Produc', NEW.ent_Num_Produc, 'ESTADO_ENT', NEW.ESTADO_ENT))//
DROP TRIGGER IF EXISTS TRG_AUD_ENTREGAS_AU//
CREATE TRIGGER TRG_AUD_ENTREGAS_AU AFTER UPDATE ON ENTREGAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'ENTREGAS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Entrega', OLD.id_Entrega, 'id_Factura', OLD.id_Factura, 'ent_Descripcion', OLD.ent_Descripcion, 'ent_FechaHora', OLD.ent_FechaHora, 'ent_Num_Produc', OLD.ent_Num_Produc, 'ESTADO_ENT', OLD.ESTADO_ENT), JSON_OBJECT('id_Entrega', NEW.id_Entrega, 'id_Factura', NEW.id_Factura, 'ent_Descripcion', NEW.ent_Descripcion, 'ent_FechaHora', NEW.ent_FechaHora, 'ent_Num_Produc', NEW.ent_Num_Produc, 'ESTADO_ENT', NEW.ESTADO_ENT))//
DROP TRIGGER IF EXISTS TRG_AUD_ENTREGAS_AD//
CREATE TRIGGER TRG_AUD_ENTREGAS_AD AFTER DELETE ON ENTREGAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'ENTREGAS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Entrega', OLD.id_Entrega, 'id_Factura', OLD.id_Factura, 'ent_Descripcion', OLD.ent_Descripcion, 'ent_FechaHora', OLD.ent_FechaHora, 'ent_Num_Produc', OLD.ent_Num_Produc, 'ESTADO_ENT', OLD.ESTADO_ENT), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_PROxENT_AI//
CREATE TRIGGER TRG_AUD_PROxENT_AI AFTER INSERT ON PROxENT FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROxENT', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Entrega', NEW.id_Entrega, 'id_Producto', NEW.id_Producto, 'pxe_Cantidad', NEW.pxe_Cantidad, 'pxe_Qty_Entregada', NEW.pxe_Qty_Entregada, 'pxe_Motivo', NEW.pxe_Motivo, 'ESTADO_PxENT', NEW.ESTADO_PxENT))//
DROP TRIGGER IF EXISTS TRG_AUD_PROxENT_AU//
CREATE TRIGGER TRG_AUD_PROxENT_AU AFTER UPDATE ON PROxENT FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROxENT', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Entrega', OLD.id_Entrega, 'id_Producto', OLD.id_Producto, 'pxe_Cantidad', OLD.pxe_Cantidad, 'pxe_Qty_Entregada', OLD.pxe_Qty_Entregada, 'pxe_Motivo', OLD.pxe_Motivo, 'ESTADO_PxENT', OLD.ESTADO_PxENT), JSON_OBJECT('id_Entrega', NEW.id_Entrega, 'id_Producto', NEW.id_Producto, 'pxe_Cantidad', NEW.pxe_Cantidad, 'pxe_Qty_Entregada', NEW.pxe_Qty_Entregada, 'pxe_Motivo', NEW.pxe_Motivo, 'ESTADO_PxENT', NEW.ESTADO_PxENT))//
DROP TRIGGER IF EXISTS TRG_AUD_PROxENT_AD//
CREATE TRIGGER TRG_AUD_PROxENT_AD AFTER DELETE ON PROxENT FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PROxENT', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Entrega', OLD.id_Entrega, 'id_Producto', OLD.id_Producto, 'pxe_Cantidad', OLD.pxe_Cantidad, 'pxe_Qty_Entregada', OLD.pxe_Qty_Entregada, 'pxe_Motivo', OLD.pxe_Motivo, 'ESTADO_PxENT', OLD.ESTADO_PxENT), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_DEPARTAMENTOS_AI//
CREATE TRIGGER TRG_AUD_DEPARTAMENTOS_AI AFTER INSERT ON DEPARTAMENTOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'DEPARTAMENTOS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Departamento', NEW.id_Departamento, 'id_Empleado', NEW.id_Empleado, 'dep_Nombre', NEW.dep_Nombre, 'dep_Telefono', NEW.dep_Telefono, 'dep_Mail', NEW.dep_Mail, 'ESTADO_DEP', NEW.ESTADO_DEP))//
DROP TRIGGER IF EXISTS TRG_AUD_DEPARTAMENTOS_AU//
CREATE TRIGGER TRG_AUD_DEPARTAMENTOS_AU AFTER UPDATE ON DEPARTAMENTOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'DEPARTAMENTOS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Departamento', OLD.id_Departamento, 'id_Empleado', OLD.id_Empleado, 'dep_Nombre', OLD.dep_Nombre, 'dep_Telefono', OLD.dep_Telefono, 'dep_Mail', OLD.dep_Mail, 'ESTADO_DEP', OLD.ESTADO_DEP), JSON_OBJECT('id_Departamento', NEW.id_Departamento, 'id_Empleado', NEW.id_Empleado, 'dep_Nombre', NEW.dep_Nombre, 'dep_Telefono', NEW.dep_Telefono, 'dep_Mail', NEW.dep_Mail, 'ESTADO_DEP', NEW.ESTADO_DEP))//
DROP TRIGGER IF EXISTS TRG_AUD_DEPARTAMENTOS_AD//
CREATE TRIGGER TRG_AUD_DEPARTAMENTOS_AD AFTER DELETE ON DEPARTAMENTOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'DEPARTAMENTOS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Departamento', OLD.id_Departamento, 'id_Empleado', OLD.id_Empleado, 'dep_Nombre', OLD.dep_Nombre, 'dep_Telefono', OLD.dep_Telefono, 'dep_Mail', OLD.dep_Mail, 'ESTADO_DEP', OLD.ESTADO_DEP), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_CARGOS_AI//
CREATE TRIGGER TRG_AUD_CARGOS_AI AFTER INSERT ON CARGOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CARGOS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Cargo', NEW.id_Cargo, 'cgo_Descripcion', NEW.cgo_Descripcion, 'ESTADO_CGO', NEW.ESTADO_CGO))//
DROP TRIGGER IF EXISTS TRG_AUD_CARGOS_AU//
CREATE TRIGGER TRG_AUD_CARGOS_AU AFTER UPDATE ON CARGOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CARGOS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Cargo', OLD.id_Cargo, 'cgo_Descripcion', OLD.cgo_Descripcion, 'ESTADO_CGO', OLD.ESTADO_CGO), JSON_OBJECT('id_Cargo', NEW.id_Cargo, 'cgo_Descripcion', NEW.cgo_Descripcion, 'ESTADO_CGO', NEW.ESTADO_CGO))//
DROP TRIGGER IF EXISTS TRG_AUD_CARGOS_AD//
CREATE TRIGGER TRG_AUD_CARGOS_AD AFTER DELETE ON CARGOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CARGOS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Cargo', OLD.id_Cargo, 'cgo_Descripcion', OLD.cgo_Descripcion, 'ESTADO_CGO', OLD.ESTADO_CGO), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_EMPLEADOS_AI//
CREATE TRIGGER TRG_AUD_EMPLEADOS_AI AFTER INSERT ON EMPLEADOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'EMPLEADOS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Empleado', NEW.id_Empleado, 'id_Departamento', NEW.id_Departamento, 'emp_Cedula', NEW.emp_Cedula, 'emp_Apellido1', NEW.emp_Apellido1, 'emp_Apellido2', NEW.emp_Apellido2, 'emp_Nombre1', NEW.emp_Nombre1, 'emp_Nombre2', NEW.emp_Nombre2, 'emp_Sexo', NEW.emp_Sexo, 'emp_FechaNacimiento', NEW.emp_FechaNacimiento, 'emp_Sueldo', NEW.emp_Sueldo, 'emp_Direccion', NEW.emp_Direccion, 'emp_Telefono', NEW.emp_Telefono, 'emp_Celular', NEW.emp_Celular, 'emp_Fotografia', NEW.emp_Fotografia, 'emp_Mail', NEW.emp_Mail, 'USER_ID', NEW.USER_ID, 'ESTADO_EMP', NEW.ESTADO_EMP))//
DROP TRIGGER IF EXISTS TRG_AUD_EMPLEADOS_AU//
CREATE TRIGGER TRG_AUD_EMPLEADOS_AU AFTER UPDATE ON EMPLEADOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'EMPLEADOS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Empleado', OLD.id_Empleado, 'id_Departamento', OLD.id_Departamento, 'emp_Cedula', OLD.emp_Cedula, 'emp_Apellido1', OLD.emp_Apellido1, 'emp_Apellido2', OLD.emp_Apellido2, 'emp_Nombre1', OLD.emp_Nombre1, 'emp_Nombre2', OLD.emp_Nombre2, 'emp_Sexo', OLD.emp_Sexo, 'emp_FechaNacimiento', OLD.emp_FechaNacimiento, 'emp_Sueldo', OLD.emp_Sueldo, 'emp_Direccion', OLD.emp_Direccion, 'emp_Telefono', OLD.emp_Telefono, 'emp_Celular', OLD.emp_Celular, 'emp_Fotografia', OLD.emp_Fotografia, 'emp_Mail', OLD.emp_Mail, 'USER_ID', OLD.USER_ID, 'ESTADO_EMP', OLD.ESTADO_EMP), JSON_OBJECT('id_Empleado', NEW.id_Empleado, 'id_Departamento', NEW.id_Departamento, 'emp_Cedula', NEW.emp_Cedula, 'emp_Apellido1', NEW.emp_Apellido1, 'emp_Apellido2', NEW.emp_Apellido2, 'emp_Nombre1', NEW.emp_Nombre1, 'emp_Nombre2', NEW.emp_Nombre2, 'emp_Sexo', NEW.emp_Sexo, 'emp_FechaNacimiento', NEW.emp_FechaNacimiento, 'emp_Sueldo', NEW.emp_Sueldo, 'emp_Direccion', NEW.emp_Direccion, 'emp_Telefono', NEW.emp_Telefono, 'emp_Celular', NEW.emp_Celular, 'emp_Fotografia', NEW.emp_Fotografia, 'emp_Mail', NEW.emp_Mail, 'USER_ID', NEW.USER_ID, 'ESTADO_EMP', NEW.ESTADO_EMP))//
DROP TRIGGER IF EXISTS TRG_AUD_EMPLEADOS_AD//
CREATE TRIGGER TRG_AUD_EMPLEADOS_AD AFTER DELETE ON EMPLEADOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'EMPLEADOS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Empleado', OLD.id_Empleado, 'id_Departamento', OLD.id_Departamento, 'emp_Cedula', OLD.emp_Cedula, 'emp_Apellido1', OLD.emp_Apellido1, 'emp_Apellido2', OLD.emp_Apellido2, 'emp_Nombre1', OLD.emp_Nombre1, 'emp_Nombre2', OLD.emp_Nombre2, 'emp_Sexo', OLD.emp_Sexo, 'emp_FechaNacimiento', OLD.emp_FechaNacimiento, 'emp_Sueldo', OLD.emp_Sueldo, 'emp_Direccion', OLD.emp_Direccion, 'emp_Telefono', OLD.emp_Telefono, 'emp_Celular', OLD.emp_Celular, 'emp_Fotografia', OLD.emp_Fotografia, 'emp_Mail', OLD.emp_Mail, 'USER_ID', OLD.USER_ID, 'ESTADO_EMP', OLD.ESTADO_EMP), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_CARGOSxEMPLEADO_AI//
CREATE TRIGGER TRG_AUD_CARGOSxEMPLEADO_AI AFTER INSERT ON CARGOSxEMPLEADO FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CARGOSxEMPLEADO', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Cargo', NEW.id_Cargo, 'id_Empleado', NEW.id_Empleado, 'cxe_Fecha_Inicio', NEW.cxe_Fecha_Inicio, 'cxe_Fecha_Fin', NEW.cxe_Fecha_Fin, 'USER_ID', NEW.USER_ID, 'ESTADO_CxE', NEW.ESTADO_CxE))//
DROP TRIGGER IF EXISTS TRG_AUD_CARGOSxEMPLEADO_AU//
CREATE TRIGGER TRG_AUD_CARGOSxEMPLEADO_AU AFTER UPDATE ON CARGOSxEMPLEADO FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CARGOSxEMPLEADO', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Cargo', OLD.id_Cargo, 'id_Empleado', OLD.id_Empleado, 'cxe_Fecha_Inicio', OLD.cxe_Fecha_Inicio, 'cxe_Fecha_Fin', OLD.cxe_Fecha_Fin, 'USER_ID', OLD.USER_ID, 'ESTADO_CxE', OLD.ESTADO_CxE), JSON_OBJECT('id_Cargo', NEW.id_Cargo, 'id_Empleado', NEW.id_Empleado, 'cxe_Fecha_Inicio', NEW.cxe_Fecha_Inicio, 'cxe_Fecha_Fin', NEW.cxe_Fecha_Fin, 'USER_ID', NEW.USER_ID, 'ESTADO_CxE', NEW.ESTADO_CxE))//
DROP TRIGGER IF EXISTS TRG_AUD_CARGOSxEMPLEADO_AD//
CREATE TRIGGER TRG_AUD_CARGOSxEMPLEADO_AD AFTER DELETE ON CARGOSxEMPLEADO FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CARGOSxEMPLEADO', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Cargo', OLD.id_Cargo, 'id_Empleado', OLD.id_Empleado, 'cxe_Fecha_Inicio', OLD.cxe_Fecha_Inicio, 'cxe_Fecha_Fin', OLD.cxe_Fecha_Fin, 'USER_ID', OLD.USER_ID, 'ESTADO_CxE', OLD.ESTADO_CxE), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_CARGAS_AI//
CREATE TRIGGER TRG_AUD_CARGAS_AI AFTER INSERT ON CARGAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CARGAS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Carga', NEW.id_Carga, 'id_Empleado', NEW.id_Empleado, 'car_Cedula', NEW.car_Cedula, 'car_Apellido1', NEW.car_Apellido1, 'car_Apellido2', NEW.car_Apellido2, 'car_Nombre1', NEW.car_Nombre1, 'car_Nombre2', NEW.car_Nombre2, 'car_Sexo', NEW.car_Sexo, 'car_FechaNacimiento', NEW.car_FechaNacimiento, 'car_Parentesco', NEW.car_Parentesco, 'car_EstadoCivil', NEW.car_EstadoCivil, 'car_Dependencia', NEW.car_Dependencia, 'USER_ID', NEW.USER_ID, 'ESTADO_CAR', NEW.ESTADO_CAR))//
DROP TRIGGER IF EXISTS TRG_AUD_CARGAS_AU//
CREATE TRIGGER TRG_AUD_CARGAS_AU AFTER UPDATE ON CARGAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CARGAS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Carga', OLD.id_Carga, 'id_Empleado', OLD.id_Empleado, 'car_Cedula', OLD.car_Cedula, 'car_Apellido1', OLD.car_Apellido1, 'car_Apellido2', OLD.car_Apellido2, 'car_Nombre1', OLD.car_Nombre1, 'car_Nombre2', OLD.car_Nombre2, 'car_Sexo', OLD.car_Sexo, 'car_FechaNacimiento', OLD.car_FechaNacimiento, 'car_Parentesco', OLD.car_Parentesco, 'car_EstadoCivil', OLD.car_EstadoCivil, 'car_Dependencia', OLD.car_Dependencia, 'USER_ID', OLD.USER_ID, 'ESTADO_CAR', OLD.ESTADO_CAR), JSON_OBJECT('id_Carga', NEW.id_Carga, 'id_Empleado', NEW.id_Empleado, 'car_Cedula', NEW.car_Cedula, 'car_Apellido1', NEW.car_Apellido1, 'car_Apellido2', NEW.car_Apellido2, 'car_Nombre1', NEW.car_Nombre1, 'car_Nombre2', NEW.car_Nombre2, 'car_Sexo', NEW.car_Sexo, 'car_FechaNacimiento', NEW.car_FechaNacimiento, 'car_Parentesco', NEW.car_Parentesco, 'car_EstadoCivil', NEW.car_EstadoCivil, 'car_Dependencia', NEW.car_Dependencia, 'USER_ID', NEW.USER_ID, 'ESTADO_CAR', NEW.ESTADO_CAR))//
DROP TRIGGER IF EXISTS TRG_AUD_CARGAS_AD//
CREATE TRIGGER TRG_AUD_CARGAS_AD AFTER DELETE ON CARGAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CARGAS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Carga', OLD.id_Carga, 'id_Empleado', OLD.id_Empleado, 'car_Cedula', OLD.car_Cedula, 'car_Apellido1', OLD.car_Apellido1, 'car_Apellido2', OLD.car_Apellido2, 'car_Nombre1', OLD.car_Nombre1, 'car_Nombre2', OLD.car_Nombre2, 'car_Sexo', OLD.car_Sexo, 'car_FechaNacimiento', OLD.car_FechaNacimiento, 'car_Parentesco', OLD.car_Parentesco, 'car_EstadoCivil', OLD.car_EstadoCivil, 'car_Dependencia', OLD.car_Dependencia, 'USER_ID', OLD.USER_ID, 'ESTADO_CAR', OLD.ESTADO_CAR), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_PAGOS_AI//
CREATE TRIGGER TRG_AUD_PAGOS_AI AFTER INSERT ON PAGOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PAGOS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Pago', NEW.id_Pago, 'pag_Descripcion', NEW.pag_Descripcion, 'pag_Fecha_Inicio', NEW.pag_Fecha_Inicio, 'pag_Fecha_Fin', NEW.pag_Fecha_Fin, 'USER_ID', NEW.USER_ID, 'ESTADO_PAG', NEW.ESTADO_PAG))//
DROP TRIGGER IF EXISTS TRG_AUD_PAGOS_AU//
CREATE TRIGGER TRG_AUD_PAGOS_AU AFTER UPDATE ON PAGOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PAGOS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Pago', OLD.id_Pago, 'pag_Descripcion', OLD.pag_Descripcion, 'pag_Fecha_Inicio', OLD.pag_Fecha_Inicio, 'pag_Fecha_Fin', OLD.pag_Fecha_Fin, 'USER_ID', OLD.USER_ID, 'ESTADO_PAG', OLD.ESTADO_PAG), JSON_OBJECT('id_Pago', NEW.id_Pago, 'pag_Descripcion', NEW.pag_Descripcion, 'pag_Fecha_Inicio', NEW.pag_Fecha_Inicio, 'pag_Fecha_Fin', NEW.pag_Fecha_Fin, 'USER_ID', NEW.USER_ID, 'ESTADO_PAG', NEW.ESTADO_PAG))//
DROP TRIGGER IF EXISTS TRG_AUD_PAGOS_AD//
CREATE TRIGGER TRG_AUD_PAGOS_AD AFTER DELETE ON PAGOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PAGOS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Pago', OLD.id_Pago, 'pag_Descripcion', OLD.pag_Descripcion, 'pag_Fecha_Inicio', OLD.pag_Fecha_Inicio, 'pag_Fecha_Fin', OLD.pag_Fecha_Fin, 'USER_ID', OLD.USER_ID, 'ESTADO_PAG', OLD.ESTADO_PAG), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_PAGxEMP_AI//
CREATE TRIGGER TRG_AUD_PAGxEMP_AI AFTER INSERT ON PAGxEMP FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PAGxEMP', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Pago', NEW.id_Pago, 'id_Empleado', NEW.id_Empleado, 'pxe_Sueldo', NEW.pxe_Sueldo, 'pxe_Bonificaciones', NEW.pxe_Bonificaciones, 'pxe_Descuentos', NEW.pxe_Descuentos, 'pxe_Valor_Neto', NEW.pxe_Valor_Neto, 'ESTADO_PxE', NEW.ESTADO_PxE))//
DROP TRIGGER IF EXISTS TRG_AUD_PAGxEMP_AU//
CREATE TRIGGER TRG_AUD_PAGxEMP_AU AFTER UPDATE ON PAGxEMP FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PAGxEMP', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Pago', OLD.id_Pago, 'id_Empleado', OLD.id_Empleado, 'pxe_Sueldo', OLD.pxe_Sueldo, 'pxe_Bonificaciones', OLD.pxe_Bonificaciones, 'pxe_Descuentos', OLD.pxe_Descuentos, 'pxe_Valor_Neto', OLD.pxe_Valor_Neto, 'ESTADO_PxE', OLD.ESTADO_PxE), JSON_OBJECT('id_Pago', NEW.id_Pago, 'id_Empleado', NEW.id_Empleado, 'pxe_Sueldo', NEW.pxe_Sueldo, 'pxe_Bonificaciones', NEW.pxe_Bonificaciones, 'pxe_Descuentos', NEW.pxe_Descuentos, 'pxe_Valor_Neto', NEW.pxe_Valor_Neto, 'ESTADO_PxE', NEW.ESTADO_PxE))//
DROP TRIGGER IF EXISTS TRG_AUD_PAGxEMP_AD//
CREATE TRIGGER TRG_AUD_PAGxEMP_AD AFTER DELETE ON PAGxEMP FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PAGxEMP', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Pago', OLD.id_Pago, 'id_Empleado', OLD.id_Empleado, 'pxe_Sueldo', OLD.pxe_Sueldo, 'pxe_Bonificaciones', OLD.pxe_Bonificaciones, 'pxe_Descuentos', OLD.pxe_Descuentos, 'pxe_Valor_Neto', OLD.pxe_Valor_Neto, 'ESTADO_PxE', OLD.ESTADO_PxE), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_BONIFICACIONES_AI//
CREATE TRIGGER TRG_AUD_BONIFICACIONES_AI AFTER INSERT ON BONIFICACIONES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'BONIFICACIONES', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Bonificacion', NEW.id_Bonificacion, 'bon_Descripcion', NEW.bon_Descripcion, 'bon_Valor', NEW.bon_Valor, 'ESTADO_BON', NEW.ESTADO_BON))//
DROP TRIGGER IF EXISTS TRG_AUD_BONIFICACIONES_AU//
CREATE TRIGGER TRG_AUD_BONIFICACIONES_AU AFTER UPDATE ON BONIFICACIONES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'BONIFICACIONES', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Bonificacion', OLD.id_Bonificacion, 'bon_Descripcion', OLD.bon_Descripcion, 'bon_Valor', OLD.bon_Valor, 'ESTADO_BON', OLD.ESTADO_BON), JSON_OBJECT('id_Bonificacion', NEW.id_Bonificacion, 'bon_Descripcion', NEW.bon_Descripcion, 'bon_Valor', NEW.bon_Valor, 'ESTADO_BON', NEW.ESTADO_BON))//
DROP TRIGGER IF EXISTS TRG_AUD_BONIFICACIONES_AD//
CREATE TRIGGER TRG_AUD_BONIFICACIONES_AD AFTER DELETE ON BONIFICACIONES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'BONIFICACIONES', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Bonificacion', OLD.id_Bonificacion, 'bon_Descripcion', OLD.bon_Descripcion, 'bon_Valor', OLD.bon_Valor, 'ESTADO_BON', OLD.ESTADO_BON), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_BONxEMPxPAG_AI//
CREATE TRIGGER TRG_AUD_BONxEMPxPAG_AI AFTER INSERT ON BONxEMPxPAG FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'BONxEMPxPAG', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Pago', NEW.id_Pago, 'id_Empleado', NEW.id_Empleado, 'id_Bonificacion', NEW.id_Bonificacion, 'bxe_Fecha', NEW.bxe_Fecha, 'bxe_Valor', NEW.bxe_Valor, 'ESTADO_BXE', NEW.ESTADO_BXE))//
DROP TRIGGER IF EXISTS TRG_AUD_BONxEMPxPAG_AU//
CREATE TRIGGER TRG_AUD_BONxEMPxPAG_AU AFTER UPDATE ON BONxEMPxPAG FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'BONxEMPxPAG', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Pago', OLD.id_Pago, 'id_Empleado', OLD.id_Empleado, 'id_Bonificacion', OLD.id_Bonificacion, 'bxe_Fecha', OLD.bxe_Fecha, 'bxe_Valor', OLD.bxe_Valor, 'ESTADO_BXE', OLD.ESTADO_BXE), JSON_OBJECT('id_Pago', NEW.id_Pago, 'id_Empleado', NEW.id_Empleado, 'id_Bonificacion', NEW.id_Bonificacion, 'bxe_Fecha', NEW.bxe_Fecha, 'bxe_Valor', NEW.bxe_Valor, 'ESTADO_BXE', NEW.ESTADO_BXE))//
DROP TRIGGER IF EXISTS TRG_AUD_BONxEMPxPAG_AD//
CREATE TRIGGER TRG_AUD_BONxEMPxPAG_AD AFTER DELETE ON BONxEMPxPAG FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'BONxEMPxPAG', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Pago', OLD.id_Pago, 'id_Empleado', OLD.id_Empleado, 'id_Bonificacion', OLD.id_Bonificacion, 'bxe_Fecha', OLD.bxe_Fecha, 'bxe_Valor', OLD.bxe_Valor, 'ESTADO_BXE', OLD.ESTADO_BXE), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_DESCUENTOS_AI//
CREATE TRIGGER TRG_AUD_DESCUENTOS_AI AFTER INSERT ON DESCUENTOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'DESCUENTOS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Descuento', NEW.id_Descuento, 'des_Descripcion', NEW.des_Descripcion, 'des_Valor', NEW.des_Valor, 'ESTADO_DES', NEW.ESTADO_DES))//
DROP TRIGGER IF EXISTS TRG_AUD_DESCUENTOS_AU//
CREATE TRIGGER TRG_AUD_DESCUENTOS_AU AFTER UPDATE ON DESCUENTOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'DESCUENTOS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Descuento', OLD.id_Descuento, 'des_Descripcion', OLD.des_Descripcion, 'des_Valor', OLD.des_Valor, 'ESTADO_DES', OLD.ESTADO_DES), JSON_OBJECT('id_Descuento', NEW.id_Descuento, 'des_Descripcion', NEW.des_Descripcion, 'des_Valor', NEW.des_Valor, 'ESTADO_DES', NEW.ESTADO_DES))//
DROP TRIGGER IF EXISTS TRG_AUD_DESCUENTOS_AD//
CREATE TRIGGER TRG_AUD_DESCUENTOS_AD AFTER DELETE ON DESCUENTOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'DESCUENTOS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Descuento', OLD.id_Descuento, 'des_Descripcion', OLD.des_Descripcion, 'des_Valor', OLD.des_Valor, 'ESTADO_DES', OLD.ESTADO_DES), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_DESxEMPxPAG_AI//
CREATE TRIGGER TRG_AUD_DESxEMPxPAG_AI AFTER INSERT ON DESxEMPxPAG FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'DESxEMPxPAG', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Pago', NEW.id_Pago, 'id_Empleado', NEW.id_Empleado, 'id_Descuento', NEW.id_Descuento, 'dxe_Fecha', NEW.dxe_Fecha, 'dxe_Valor', NEW.dxe_Valor, 'ESTADO_DXE', NEW.ESTADO_DXE))//
DROP TRIGGER IF EXISTS TRG_AUD_DESxEMPxPAG_AU//
CREATE TRIGGER TRG_AUD_DESxEMPxPAG_AU AFTER UPDATE ON DESxEMPxPAG FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'DESxEMPxPAG', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Pago', OLD.id_Pago, 'id_Empleado', OLD.id_Empleado, 'id_Descuento', OLD.id_Descuento, 'dxe_Fecha', OLD.dxe_Fecha, 'dxe_Valor', OLD.dxe_Valor, 'ESTADO_DXE', OLD.ESTADO_DXE), JSON_OBJECT('id_Pago', NEW.id_Pago, 'id_Empleado', NEW.id_Empleado, 'id_Descuento', NEW.id_Descuento, 'dxe_Fecha', NEW.dxe_Fecha, 'dxe_Valor', NEW.dxe_Valor, 'ESTADO_DXE', NEW.ESTADO_DXE))//
DROP TRIGGER IF EXISTS TRG_AUD_DESxEMPxPAG_AD//
CREATE TRIGGER TRG_AUD_DESxEMPxPAG_AD AFTER DELETE ON DESxEMPxPAG FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'DESxEMPxPAG', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Pago', OLD.id_Pago, 'id_Empleado', OLD.id_Empleado, 'id_Descuento', OLD.id_Descuento, 'dxe_Fecha', OLD.dxe_Fecha, 'dxe_Valor', OLD.dxe_Valor, 'ESTADO_DXE', OLD.ESTADO_DXE), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_BANCOS_AI//
CREATE TRIGGER TRG_AUD_BANCOS_AI AFTER INSERT ON BANCOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'BANCOS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Banco', NEW.id_Banco, 'ban_Nombre', NEW.ban_Nombre, 'ESTADO_BAN', NEW.ESTADO_BAN))//
DROP TRIGGER IF EXISTS TRG_AUD_BANCOS_AU//
CREATE TRIGGER TRG_AUD_BANCOS_AU AFTER UPDATE ON BANCOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'BANCOS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Banco', OLD.id_Banco, 'ban_Nombre', OLD.ban_Nombre, 'ESTADO_BAN', OLD.ESTADO_BAN), JSON_OBJECT('id_Banco', NEW.id_Banco, 'ban_Nombre', NEW.ban_Nombre, 'ESTADO_BAN', NEW.ESTADO_BAN))//
DROP TRIGGER IF EXISTS TRG_AUD_BANCOS_AD//
CREATE TRIGGER TRG_AUD_BANCOS_AD AFTER DELETE ON BANCOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'BANCOS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Banco', OLD.id_Banco, 'ban_Nombre', OLD.ban_Nombre, 'ESTADO_BAN', OLD.ESTADO_BAN), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_CENTROS_COSTOS_AI//
CREATE TRIGGER TRG_AUD_CENTROS_COSTOS_AI AFTER INSERT ON CENTROS_COSTOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CENTROS_COSTOS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_CentroCosto', NEW.id_CentroCosto, 'id_Departamento', NEW.id_Departamento, 'cco_Nombre', NEW.cco_Nombre, 'cco_PresupuestoMensual', NEW.cco_PresupuestoMensual, 'ESTADO_CCO', NEW.ESTADO_CCO))//
DROP TRIGGER IF EXISTS TRG_AUD_CENTROS_COSTOS_AU//
CREATE TRIGGER TRG_AUD_CENTROS_COSTOS_AU AFTER UPDATE ON CENTROS_COSTOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CENTROS_COSTOS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_CentroCosto', OLD.id_CentroCosto, 'id_Departamento', OLD.id_Departamento, 'cco_Nombre', OLD.cco_Nombre, 'cco_PresupuestoMensual', OLD.cco_PresupuestoMensual, 'ESTADO_CCO', OLD.ESTADO_CCO), JSON_OBJECT('id_CentroCosto', NEW.id_CentroCosto, 'id_Departamento', NEW.id_Departamento, 'cco_Nombre', NEW.cco_Nombre, 'cco_PresupuestoMensual', NEW.cco_PresupuestoMensual, 'ESTADO_CCO', NEW.ESTADO_CCO))//
DROP TRIGGER IF EXISTS TRG_AUD_CENTROS_COSTOS_AD//
CREATE TRIGGER TRG_AUD_CENTROS_COSTOS_AD AFTER DELETE ON CENTROS_COSTOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CENTROS_COSTOS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_CentroCosto', OLD.id_CentroCosto, 'id_Departamento', OLD.id_Departamento, 'cco_Nombre', OLD.cco_Nombre, 'cco_PresupuestoMensual', OLD.cco_PresupuestoMensual, 'ESTADO_CCO', OLD.ESTADO_CCO), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_TIPO_CUENTA_AI//
CREATE TRIGGER TRG_AUD_TIPO_CUENTA_AI AFTER INSERT ON TIPO_CUENTA FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'TIPO_CUENTA', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Tipo_Cta', NEW.id_Tipo_Cta, 'tip_Descripcion', NEW.tip_Descripcion))//
DROP TRIGGER IF EXISTS TRG_AUD_TIPO_CUENTA_AU//
CREATE TRIGGER TRG_AUD_TIPO_CUENTA_AU AFTER UPDATE ON TIPO_CUENTA FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'TIPO_CUENTA', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Tipo_Cta', OLD.id_Tipo_Cta, 'tip_Descripcion', OLD.tip_Descripcion), JSON_OBJECT('id_Tipo_Cta', NEW.id_Tipo_Cta, 'tip_Descripcion', NEW.tip_Descripcion))//
DROP TRIGGER IF EXISTS TRG_AUD_TIPO_CUENTA_AD//
CREATE TRIGGER TRG_AUD_TIPO_CUENTA_AD AFTER DELETE ON TIPO_CUENTA FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'TIPO_CUENTA', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Tipo_Cta', OLD.id_Tipo_Cta, 'tip_Descripcion', OLD.tip_Descripcion), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_CUENTAS_AI//
CREATE TRIGGER TRG_AUD_CUENTAS_AI AFTER INSERT ON CUENTAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CUENTAS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Cuenta', NEW.id_Cuenta, 'cue_Descripcion', NEW.cue_Descripcion, 'cue_Tipo', NEW.cue_Tipo, 'cue_DEBE00', NEW.cue_DEBE00, 'cue_DEBE02', NEW.cue_DEBE02, 'cue_DEBE04', NEW.cue_DEBE04, 'cue_DEBE06', NEW.cue_DEBE06, 'cue_DEBE08', NEW.cue_DEBE08, 'cue_DEBE10', NEW.cue_DEBE10, 'cue_DEBE12', NEW.cue_DEBE12, 'cue_HABER00', NEW.cue_HABER00, 'cue_HABER02', NEW.cue_HABER02, 'cue_HABER04', NEW.cue_HABER04, 'cue_HABER06', NEW.cue_HABER06, 'cue_HABER08', NEW.cue_HABER08, 'cue_HABER10', NEW.cue_HABER10, 'cue_HABER12', NEW.cue_HABER12, 'ESTADO_CUE', NEW.ESTADO_CUE))//
DROP TRIGGER IF EXISTS TRG_AUD_CUENTAS_AU//
CREATE TRIGGER TRG_AUD_CUENTAS_AU AFTER UPDATE ON CUENTAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CUENTAS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Cuenta', OLD.id_Cuenta, 'cue_Descripcion', OLD.cue_Descripcion, 'cue_Tipo', OLD.cue_Tipo, 'cue_DEBE00', OLD.cue_DEBE00, 'cue_DEBE02', OLD.cue_DEBE02, 'cue_DEBE04', OLD.cue_DEBE04, 'cue_DEBE06', OLD.cue_DEBE06, 'cue_DEBE08', OLD.cue_DEBE08, 'cue_DEBE10', OLD.cue_DEBE10, 'cue_DEBE12', OLD.cue_DEBE12, 'cue_HABER00', OLD.cue_HABER00, 'cue_HABER02', OLD.cue_HABER02, 'cue_HABER04', OLD.cue_HABER04, 'cue_HABER06', OLD.cue_HABER06, 'cue_HABER08', OLD.cue_HABER08, 'cue_HABER10', OLD.cue_HABER10, 'cue_HABER12', OLD.cue_HABER12, 'ESTADO_CUE', OLD.ESTADO_CUE), JSON_OBJECT('id_Cuenta', NEW.id_Cuenta, 'cue_Descripcion', NEW.cue_Descripcion, 'cue_Tipo', NEW.cue_Tipo, 'cue_DEBE00', NEW.cue_DEBE00, 'cue_DEBE02', NEW.cue_DEBE02, 'cue_DEBE04', NEW.cue_DEBE04, 'cue_DEBE06', NEW.cue_DEBE06, 'cue_DEBE08', NEW.cue_DEBE08, 'cue_DEBE10', NEW.cue_DEBE10, 'cue_DEBE12', NEW.cue_DEBE12, 'cue_HABER00', NEW.cue_HABER00, 'cue_HABER02', NEW.cue_HABER02, 'cue_HABER04', NEW.cue_HABER04, 'cue_HABER06', NEW.cue_HABER06, 'cue_HABER08', NEW.cue_HABER08, 'cue_HABER10', NEW.cue_HABER10, 'cue_HABER12', NEW.cue_HABER12, 'ESTADO_CUE', NEW.ESTADO_CUE))//
DROP TRIGGER IF EXISTS TRG_AUD_CUENTAS_AD//
CREATE TRIGGER TRG_AUD_CUENTAS_AD AFTER DELETE ON CUENTAS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CUENTAS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Cuenta', OLD.id_Cuenta, 'cue_Descripcion', OLD.cue_Descripcion, 'cue_Tipo', OLD.cue_Tipo, 'cue_DEBE00', OLD.cue_DEBE00, 'cue_DEBE02', OLD.cue_DEBE02, 'cue_DEBE04', OLD.cue_DEBE04, 'cue_DEBE06', OLD.cue_DEBE06, 'cue_DEBE08', OLD.cue_DEBE08, 'cue_DEBE10', OLD.cue_DEBE10, 'cue_DEBE12', OLD.cue_DEBE12, 'cue_HABER00', OLD.cue_HABER00, 'cue_HABER02', OLD.cue_HABER02, 'cue_HABER04', OLD.cue_HABER04, 'cue_HABER06', OLD.cue_HABER06, 'cue_HABER08', OLD.cue_HABER08, 'cue_HABER10', OLD.cue_HABER10, 'cue_HABER12', OLD.cue_HABER12, 'ESTADO_CUE', OLD.ESTADO_CUE), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_ASIENTOS_AI//
CREATE TRIGGER TRG_AUD_ASIENTOS_AI AFTER INSERT ON ASIENTOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'ASIENTOS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Asiento', NEW.id_Asiento, 'asi_Descripcion', NEW.asi_Descripcion, 'asi_Total_Debe', NEW.asi_Total_Debe, 'asi_Total_Haber', NEW.asi_Total_Haber, 'asi_FechaHora', NEW.asi_FechaHora, 'USER_ID', NEW.USER_ID, 'ESTADO_ASI', NEW.ESTADO_ASI))//
DROP TRIGGER IF EXISTS TRG_AUD_ASIENTOS_AU//
CREATE TRIGGER TRG_AUD_ASIENTOS_AU AFTER UPDATE ON ASIENTOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'ASIENTOS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Asiento', OLD.id_Asiento, 'asi_Descripcion', OLD.asi_Descripcion, 'asi_Total_Debe', OLD.asi_Total_Debe, 'asi_Total_Haber', OLD.asi_Total_Haber, 'asi_FechaHora', OLD.asi_FechaHora, 'USER_ID', OLD.USER_ID, 'ESTADO_ASI', OLD.ESTADO_ASI), JSON_OBJECT('id_Asiento', NEW.id_Asiento, 'asi_Descripcion', NEW.asi_Descripcion, 'asi_Total_Debe', NEW.asi_Total_Debe, 'asi_Total_Haber', NEW.asi_Total_Haber, 'asi_FechaHora', NEW.asi_FechaHora, 'USER_ID', NEW.USER_ID, 'ESTADO_ASI', NEW.ESTADO_ASI))//
DROP TRIGGER IF EXISTS TRG_AUD_ASIENTOS_AD//
CREATE TRIGGER TRG_AUD_ASIENTOS_AD AFTER DELETE ON ASIENTOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'ASIENTOS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Asiento', OLD.id_Asiento, 'asi_Descripcion', OLD.asi_Descripcion, 'asi_Total_Debe', OLD.asi_Total_Debe, 'asi_Total_Haber', OLD.asi_Total_Haber, 'asi_FechaHora', OLD.asi_FechaHora, 'USER_ID', OLD.USER_ID, 'ESTADO_ASI', OLD.ESTADO_ASI), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_CTAxASI_AI//
CREATE TRIGGER TRG_AUD_CTAxASI_AI AFTER INSERT ON CTAxASI FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CTAxASI', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Asiento', NEW.id_Asiento, 'id_Cuenta', NEW.id_Cuenta, 'id_CentroCosto', NEW.id_CentroCosto, 'cxa_Debe', NEW.cxa_Debe, 'cxa_Haber', NEW.cxa_Haber, 'ESTADO_CXA', NEW.ESTADO_CXA))//
DROP TRIGGER IF EXISTS TRG_AUD_CTAxASI_AU//
CREATE TRIGGER TRG_AUD_CTAxASI_AU AFTER UPDATE ON CTAxASI FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CTAxASI', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Asiento', OLD.id_Asiento, 'id_Cuenta', OLD.id_Cuenta, 'id_CentroCosto', OLD.id_CentroCosto, 'cxa_Debe', OLD.cxa_Debe, 'cxa_Haber', OLD.cxa_Haber, 'ESTADO_CXA', OLD.ESTADO_CXA), JSON_OBJECT('id_Asiento', NEW.id_Asiento, 'id_Cuenta', NEW.id_Cuenta, 'id_CentroCosto', NEW.id_CentroCosto, 'cxa_Debe', NEW.cxa_Debe, 'cxa_Haber', NEW.cxa_Haber, 'ESTADO_CXA', NEW.ESTADO_CXA))//
DROP TRIGGER IF EXISTS TRG_AUD_CTAxASI_AD//
CREATE TRIGGER TRG_AUD_CTAxASI_AD AFTER DELETE ON CTAxASI FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'CTAxASI', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Asiento', OLD.id_Asiento, 'id_Cuenta', OLD.id_Cuenta, 'id_CentroCosto', OLD.id_CentroCosto, 'cxa_Debe', OLD.cxa_Debe, 'cxa_Haber', OLD.cxa_Haber, 'ESTADO_CXA', OLD.ESTADO_CXA), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_USUARIOS_AI//
CREATE TRIGGER TRG_AUD_USUARIOS_AI AFTER INSERT ON USUARIOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'USUARIOS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Usuario', NEW.id_Usuario, 'id_Empleado', NEW.id_Empleado, 'usr_Username', NEW.usr_Username, 'usr_IntentosFallidos', NEW.usr_IntentosFallidos, 'usr_UltimoAcceso', NEW.usr_UltimoAcceso, 'usr_RequiereCambioClave', NEW.usr_RequiereCambioClave, 'usr_FechaCambioClave', NEW.usr_FechaCambioClave, 'ESTADO_USR', NEW.ESTADO_USR))//
DROP TRIGGER IF EXISTS TRG_AUD_USUARIOS_AU//
CREATE TRIGGER TRG_AUD_USUARIOS_AU AFTER UPDATE ON USUARIOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'USUARIOS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Usuario', OLD.id_Usuario, 'id_Empleado', OLD.id_Empleado, 'usr_Username', OLD.usr_Username, 'usr_IntentosFallidos', OLD.usr_IntentosFallidos, 'usr_UltimoAcceso', OLD.usr_UltimoAcceso, 'usr_RequiereCambioClave', OLD.usr_RequiereCambioClave, 'usr_FechaCambioClave', OLD.usr_FechaCambioClave, 'ESTADO_USR', OLD.ESTADO_USR), JSON_OBJECT('id_Usuario', NEW.id_Usuario, 'id_Empleado', NEW.id_Empleado, 'usr_Username', NEW.usr_Username, 'usr_IntentosFallidos', NEW.usr_IntentosFallidos, 'usr_UltimoAcceso', NEW.usr_UltimoAcceso, 'usr_RequiereCambioClave', NEW.usr_RequiereCambioClave, 'usr_FechaCambioClave', NEW.usr_FechaCambioClave, 'ESTADO_USR', NEW.ESTADO_USR))//
DROP TRIGGER IF EXISTS TRG_AUD_USUARIOS_AD//
CREATE TRIGGER TRG_AUD_USUARIOS_AD AFTER DELETE ON USUARIOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'USUARIOS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Usuario', OLD.id_Usuario, 'id_Empleado', OLD.id_Empleado, 'usr_Username', OLD.usr_Username, 'usr_IntentosFallidos', OLD.usr_IntentosFallidos, 'usr_UltimoAcceso', OLD.usr_UltimoAcceso, 'usr_RequiereCambioClave', OLD.usr_RequiereCambioClave, 'usr_FechaCambioClave', OLD.usr_FechaCambioClave, 'ESTADO_USR', OLD.ESTADO_USR), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_ROLES_AI//
CREATE TRIGGER TRG_AUD_ROLES_AI AFTER INSERT ON ROLES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'ROLES', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Rol', NEW.id_Rol, 'rol_Nombre', NEW.rol_Nombre, 'rol_Descripcion', NEW.rol_Descripcion, 'ESTADO_ROL', NEW.ESTADO_ROL))//
DROP TRIGGER IF EXISTS TRG_AUD_ROLES_AU//
CREATE TRIGGER TRG_AUD_ROLES_AU AFTER UPDATE ON ROLES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'ROLES', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Rol', OLD.id_Rol, 'rol_Nombre', OLD.rol_Nombre, 'rol_Descripcion', OLD.rol_Descripcion, 'ESTADO_ROL', OLD.ESTADO_ROL), JSON_OBJECT('id_Rol', NEW.id_Rol, 'rol_Nombre', NEW.rol_Nombre, 'rol_Descripcion', NEW.rol_Descripcion, 'ESTADO_ROL', NEW.ESTADO_ROL))//
DROP TRIGGER IF EXISTS TRG_AUD_ROLES_AD//
CREATE TRIGGER TRG_AUD_ROLES_AD AFTER DELETE ON ROLES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'ROLES', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Rol', OLD.id_Rol, 'rol_Nombre', OLD.rol_Nombre, 'rol_Descripcion', OLD.rol_Descripcion, 'ESTADO_ROL', OLD.ESTADO_ROL), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_USUARIOSxROLES_AI//
CREATE TRIGGER TRG_AUD_USUARIOSxROLES_AI AFTER INSERT ON USUARIOSxROLES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'USUARIOSxROLES', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Usuario', NEW.id_Usuario, 'id_Rol', NEW.id_Rol, 'ESTADO_UxR', NEW.ESTADO_UxR))//
DROP TRIGGER IF EXISTS TRG_AUD_USUARIOSxROLES_AU//
CREATE TRIGGER TRG_AUD_USUARIOSxROLES_AU AFTER UPDATE ON USUARIOSxROLES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'USUARIOSxROLES', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Usuario', OLD.id_Usuario, 'id_Rol', OLD.id_Rol, 'ESTADO_UxR', OLD.ESTADO_UxR), JSON_OBJECT('id_Usuario', NEW.id_Usuario, 'id_Rol', NEW.id_Rol, 'ESTADO_UxR', NEW.ESTADO_UxR))//
DROP TRIGGER IF EXISTS TRG_AUD_USUARIOSxROLES_AD//
CREATE TRIGGER TRG_AUD_USUARIOSxROLES_AD AFTER DELETE ON USUARIOSxROLES FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'USUARIOSxROLES', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Usuario', OLD.id_Usuario, 'id_Rol', OLD.id_Rol, 'ESTADO_UxR', OLD.ESTADO_UxR), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_PERMISOS_AI//
CREATE TRIGGER TRG_AUD_PERMISOS_AI AFTER INSERT ON PERMISOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PERMISOS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Permiso', NEW.id_Permiso, 'prm_Modulo', NEW.prm_Modulo, 'prm_Accion', NEW.prm_Accion, 'prm_Descripcion', NEW.prm_Descripcion, 'ESTADO_PRM', NEW.ESTADO_PRM))//
DROP TRIGGER IF EXISTS TRG_AUD_PERMISOS_AU//
CREATE TRIGGER TRG_AUD_PERMISOS_AU AFTER UPDATE ON PERMISOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PERMISOS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Permiso', OLD.id_Permiso, 'prm_Modulo', OLD.prm_Modulo, 'prm_Accion', OLD.prm_Accion, 'prm_Descripcion', OLD.prm_Descripcion, 'ESTADO_PRM', OLD.ESTADO_PRM), JSON_OBJECT('id_Permiso', NEW.id_Permiso, 'prm_Modulo', NEW.prm_Modulo, 'prm_Accion', NEW.prm_Accion, 'prm_Descripcion', NEW.prm_Descripcion, 'ESTADO_PRM', NEW.ESTADO_PRM))//
DROP TRIGGER IF EXISTS TRG_AUD_PERMISOS_AD//
CREATE TRIGGER TRG_AUD_PERMISOS_AD AFTER DELETE ON PERMISOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'PERMISOS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Permiso', OLD.id_Permiso, 'prm_Modulo', OLD.prm_Modulo, 'prm_Accion', OLD.prm_Accion, 'prm_Descripcion', OLD.prm_Descripcion, 'ESTADO_PRM', OLD.ESTADO_PRM), NULL)//
DROP TRIGGER IF EXISTS TRG_AUD_ROLESxPERMISOS_AI//
CREATE TRIGGER TRG_AUD_ROLESxPERMISOS_AI AFTER INSERT ON ROLESxPERMISOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'ROLESxPERMISOS', 'INSERT', NULLIF(@auditoria_ip, ''), NULL, JSON_OBJECT('id_Rol', NEW.id_Rol, 'id_Permiso', NEW.id_Permiso, 'ESTADO_RxP', NEW.ESTADO_RxP))//
DROP TRIGGER IF EXISTS TRG_AUD_ROLESxPERMISOS_AU//
CREATE TRIGGER TRG_AUD_ROLESxPERMISOS_AU AFTER UPDATE ON ROLESxPERMISOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'ROLESxPERMISOS', 'UPDATE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Rol', OLD.id_Rol, 'id_Permiso', OLD.id_Permiso, 'ESTADO_RxP', OLD.ESTADO_RxP), JSON_OBJECT('id_Rol', NEW.id_Rol, 'id_Permiso', NEW.id_Permiso, 'ESTADO_RxP', NEW.ESTADO_RxP))//
DROP TRIGGER IF EXISTS TRG_AUD_ROLESxPERMISOS_AD//
CREATE TRIGGER TRG_AUD_ROLESxPERMISOS_AD AFTER DELETE ON ROLESxPERMISOS FOR EACH ROW
INSERT INTO LOG_AUDITORIA
    (id_Log, id_Usuario, log_FechaHora, log_TablaAfectada, log_Accion, log_IP, log_ValorAnterior, log_ValorNuevo)
VALUES
    (LEFT(REPLACE(UUID(), '-', ''), 15), NULLIF(@auditoria_usuario, ''), NOW(), 'ROLESxPERMISOS', 'DELETE', NULLIF(@auditoria_ip, ''), JSON_OBJECT('id_Rol', OLD.id_Rol, 'id_Permiso', OLD.id_Permiso, 'ESTADO_RxP', OLD.ESTADO_RxP), NULL)//
DELIMITER ;
