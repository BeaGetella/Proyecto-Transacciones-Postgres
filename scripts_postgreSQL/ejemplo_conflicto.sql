----------------------------------------------------------------
-----SCRIPT 3: SIMULACIÓN DE CONFLICTOS ENTRE SESIONES
----------------------------------------------------------------
-- Todos los ejemplos requieren DOS terminales de psql.
-- Ejecutar los bloques SESIÓN A y SESIÓN B por separado
-- en el orden que.
-- ============================================================


-- ------------------------------------------------------------
-- SETUP Crear las tablas de datos
-- ------------------------------------------------------------
CREATE TABLE cuentasC (
    cuenta_id  SERIAL PRIMARY KEY,
    titular    VARCHAR(100) NOT NULL,
    saldo      NUMERIC(12, 2) NOT NULL DEFAULT 0
);

CREATE TABLE pedidos (
    id     SERIAL PRIMARY KEY,
    estado VARCHAR(50)
);

------------------------------------------------
--Insertar datos para realizar pruebas
------------------------------------------------
INSERT INTO cuentas (titular, saldo) VALUES
    ('Arely García',   1000.00),
    ('Carlos Slim', 2500.50),
    ('María Gonzales',   800.75),
    ('Luis Martín',  3200.00),
    ('Karen Perez',    150.00);

INSERT INTO pedidos (estado) VALUES
    ('pendiente'),
    ('pendiente'),
    ('pendiente');


-- ------------------------------------------------------------
-- EJEMPLO 1: LECTURA SUCIA (Dirty Read) — Teórico
-- PostgreSQL NO permite dirty reads porque su nivel mínimo
-- es READ COMMITTED. Este ejemplo muestra por qué es
-- importante protegerse: si A hace ROLLBACK, B habría
-- leído un dato que nunca existió realmente.
-- ------------------------------------------------------------

----------SESIÓN A
BEGIN;
INSERT INTO cuentas (titular, saldo) VALUES ('Temporal', 500.00);
-- El registro existe solo dentro de la transacción de A.
-- No se hace COMMIT todavía.

----------SESIÓN B
BEGIN;
SELECT * FROM cuentas WHERE titular = 'Temporal';
-- Resultado: ninguna fila.
-- PostgreSQL protege contra dirty reads por diseño.
COMMIT;

-----SESIÓN A
ROLLBACK;
-- El registro desaparece. Sesión B nunca lo vio: correcto.


-- ------------------------------------------------------------
-- EJEMPLO 2: LECTURA IRREPETIBLE (Non-Repeatable Read)
-- Sesión A lee el saldo dos veces dentro de la misma
-- transacción y obtiene valores distintos porque Sesión B
-- modificó y confirmó el dato entre ambas lecturas.
-- ------------------------------------------------------------

--------SESIÓN A
BEGIN;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

SELECT saldo FROM cuentas WHERE cuenta_id = 2;
-- Primera lectura el resultado es: 2500.50
-- Dejar la transacción abierta.

-----SESIÓN B
BEGIN;
UPDATE cuentas SET saldo = 999.00 WHERE cuenta_id = 2;
COMMIT;
-- Sesión B modifica y confirma el cambio.

-----SESIÓN A (misma transacción) 
SELECT saldo FROM cuentas WHERE cuenta_id = 2;
-- Segunda lectura el resultado es: 999.00 y un valor diferente
-- El mismo SELECT devolvió un resultado distinto dentro
-- de la misma transacción: esto es una lectura irrepetible.
COMMIT;


-- ------------------------------------------------------------
-- EJEMPLO 3: LECTURA FANTASMA (Phantom Read)
-- Sesión A ejecuta la misma consulta dos veces. Con
-- READ COMMITTED aparece una fila nueva que Sesión B insertó.
-- Con REPEATABLE READ esto no ocurre en PostgreSQL.
-- ------------------------------------------------------------

----SESIÓN A con READ COMMITTED (el fantasma sí aparece)
BEGIN;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

SELECT * FROM pedidos WHERE estado = 'pendiente';
-- Primera consulta → devuelve 3 filas.
-- Dejar la transacción abierta.

-----SESIÓN B
BEGIN;
INSERT INTO pedidos (estado) VALUES ('pendiente');
COMMIT;
-- Sesión B inserta un nuevo pedido y confirma.

-- == SESIÓN A (misma transacción) ==
SELECT * FROM pedidos WHERE estado = 'pendiente';
-- Segunda consulta → devuelve 4 filas y aparece el "fantasma"
-- La fila nueva de Sesión B es visible porque READ COMMITTED
-- siempre lee el estado más reciente confirmado.
COMMIT;


-- ------------------------------------------------------------
-- EJEMPLO 4: DEADLOCK (Interbloqueo)
-- A bloquea la fila 1 e intenta bloquear la fila 2.
-- B bloquea la fila 2 e intenta bloquear la fila 1.
-- Ninguna puede avanzar: PostgreSQL detecta el ciclo y
-- aborta una de las dos transacciones automáticamente.
-- ------------------------------------------------------------

-----SESIÓN A 
BEGIN;
UPDATE cuentas SET saldo = saldo - 100 WHERE cuenta_id = 1;
-- A bloquea la fila 1. Ir a Sesión B antes de continuar.

------SESIÓN B 
BEGIN;
UPDATE cuentas SET saldo = saldo - 100 WHERE cuenta_id = 2;
-- B bloquea la fila 2. Ahora B intenta bloquear la fila 1:
UPDATE cuentas SET saldo = saldo + 100 WHERE cuenta_id = 1;
-- Sesión B queda en espera porque A tiene la fila 1.

------SESIÓN A (continúa) 
UPDATE cuentas SET saldo = saldo + 100 WHERE cuenta_id = 2;
-- A intenta bloquear la fila 2, que tiene B → DEADLOCK
-- ERROR: deadlock detected
-- PostgreSQL aborta una de las dos sesiones automáticamente.
-- La sesión abortada recibe el error y debe hacer ROLLBACK.

ROLLBACK; -- Ejecutar en la sesión que recibió el error.


-- ------------------------------------------------------------
-- MONITOREO EN TIEMPO REAL
-- Ejecutar en una TERCERA sesión mientras los conflictos
-- anteriores están activos para ver qué sesiones están
-- esperando un bloqueo.
-- ------------------------------------------------------------
SELECT
    --ID del proceso PostgreSQL
    pid,       
	-- Tipo de espera (Lock)
    wait_event_type,  
	-- Evento específico que espera
    wait_event,  
	--Estado: active, idle in transaction
    state,    
	-- Última consulta de esa sesión
    query              
FROM pg_stat_activity
WHERE wait_event_type = 'Lock';
-- Si aparecen filas, hay sesiones bloqueadas en este momento.