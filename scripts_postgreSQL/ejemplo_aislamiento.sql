---------------------------------------------------------------
------SCRIPT 2: NIVELES DE AISLAMIENTO
----------------------------------------------------------------
-- Los ejemplos con SESIÓN A y SESIÓN B deben ejecutarse
-- en dos terminales distintas de psql de forma intercalada.
-- ============================================================


-- ------------------------------------------------------------
-- SETUP Se deben crear estas tablas antes de iniciar
-- ------------------------------------------------------------
CREATE TABLE cuentasA (
    cuenta_id  SERIAL PRIMARY KEY,
    titular    VARCHAR(100) NOT NULL,
    saldo      NUMERIC(12, 2) NOT NULL DEFAULT 0
);

CREATE TABLE resumen (
    fecha  DATE,
    total  NUMERIC(12, 2)
);

-----------------------------------
--Insertar datos para ejemplo
-----------------------------------
INSERT INTO cuentas (titular, saldo) VALUES
    ('Cindy Pú',   1000.00),
    ('Elisa Martín', 2500.50),
    ('Josue Pérez',   800.75),
    ('Sandra Torres',  3200.00),
    ('Reina Castro',    150.00);


-- ------------------------------------------------------------
-- EJEMPLO 1: READ COMMITTED — Lectura no repetible
-- La misma consulta dentro de una transacción puede devolver
-- resultados distintos si otra sesión confirma cambios.
-- Es el nivel por defecto en PostgreSQL.
-- ------------------------------------------------------------

----SESIÓN A ( Se ejecuta primero) 
BEGIN;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

SELECT saldo FROM cuentas WHERE cuenta_id = 1;
-- Primera lectura → resultado: 1000.00
-- Dejar la transacción abierta e ir a Sesión B.

-----SESIÓN B (ejecutar mientras SESION A sigue abierta)
BEGIN;
UPDATE cuentas SET saldo = 50.00 WHERE cuenta_id = 1;
COMMIT;
-- Sesión B modifica y confirma. El saldo real ahora es 50.00

-----SESIÓN A (continúa en la misma transacción) 
SELECT saldo FROM cuentas WHERE cuenta_id = 1;
-- Segunda lectura el resultado: 50.00 y es un valor diferente
-- READ COMMITTED siempre ve los datos ya confirmados,
-- por eso el mismo SELECT devuelve un resultado distinto.
COMMIT;


-- ------------------------------------------------------------
-- EJEMPLO 2: REPEATABLE READ — PostgreSQL evita el fantasma
-- PostgreSQL implementa REPEATABLE READ con MVCC (snapshot),
-- por lo que la Sesión A NO verá filas nuevas insertadas
-- por Sesión B. Esto es distinto a otros motores de BD.
-- ------------------------------------------------------------

----SESIÓN A (ejecutar primero)---
BEGIN;
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;

SELECT * FROM cuentas WHERE saldo > 100;
-- La primera lectura devuelve las filas actuales.
-- Se deja la transacción abierta e ir a Sesión B.

----SESIÓN B (ejecutar mientras A sigue abierta)---
BEGIN;
INSERT INTO cuentas (titular, saldo) VALUES ('Nueva Cuenta', 300.00);
COMMIT;
-- Sesión B inserta una nueva fila y confirma.

----SESIÓN A (continúa en la misma transacción)
SELECT * FROM cuentas WHERE saldo > 100;
-- La segunda lectura devuelve las mismas filas que antes.
-- La fila nueva de Sesión B NO aparece porque PostgreSQL
-- trabaja con una instantánea fija desde el inicio.
COMMIT;


-- ------------------------------------------------------------
-- EJEMPLO 3: SERIALIZABLE — Anomalía de serialización
-- PostgreSQL detecta cuando dos transacciones concurrentes
-- producen un resultado imposible en ejecución secuencial
-- y aborta una de ellas automáticamente.
-- ------------------------------------------------------------

-----SESIÓN A (Se ejecuta primero)
BEGIN;
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;

SELECT SUM(saldo) FROM cuentas;
-- Resultado: 7651.25 (suma de todos los saldos)

INSERT INTO resumen (fecha, total)
VALUES (CURRENT_DATE, 7651.25);
-- A inserta su resumen. Dejar la transacción abierta.

----SESIÓN B (ejecutar al mismo tiempo que A) 
BEGIN;
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;

SELECT SUM(saldo) FROM cuentas;
-- También ve 7651.25 (el mismo resulado que A)

INSERT INTO resumen (fecha, total)
VALUES (CURRENT_DATE, 7651.25);
-- B también inserta un resumen con el mismo valor.

COMMIT;
-- Sesión B confirma sin problemas por ser la primera.

----SESIÓN A intenta confirmar
COMMIT;
-- ERROR: could not serialize access due to read/write dependencies
-- PostgreSQL aborta A porque detecta que ambas transacciones
-- leyeron y escribieron los mismos datos de forma conflictiva.
-- Solo queda el resumen de B en la tabla.