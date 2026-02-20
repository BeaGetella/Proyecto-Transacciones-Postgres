--------------------------------------------------------------
-----SCRIPT 1: BLOQUEOS EXPLÍCITOS (LOCK)
------------------------------------------------------------------

-- ------------------------------------------------------------
-- SETUP Debemos crear las siguientes tablas 
-- ------------------------------------------------------------
CREATE TABLE cuentas (
    cuenta_id  SERIAL PRIMARY KEY,
    titular    VARCHAR(100) NOT NULL,
    saldo      NUMERIC(12, 2) NOT NULL DEFAULT 0
);

CREATE TABLE inventario (
    producto_id SERIAL PRIMARY KEY,
    nombre      VARCHAR(100) NOT NULL,
    cantidad    INT NOT NULL DEFAULT 0
);

------------------------------------------------
--Insertar datos a nuestras tablas 
------------------------------------------------
INSERT INTO cuentas (titular, saldo) VALUES
    ('Ana García',   1000.00),
    ('Carlos López', 2500.50),
    ('María Pérez',   800.75),
    ('Luis Torres',  3200.00),
    ('Pedro Ruiz',    150.00);

INSERT INTO inventario (nombre, cantidad) VALUES
    ('Laptop',       50),
    ('Mouse',       200),
    ('Teclado',     150),
    ('Monitor',      30),
    ('Auriculares', 100);


-- ------------------------------------------------------------
-- EJEMPLO 1: SHARE MODE
-- Permite lecturas concurrentes pero bloquea escrituras.
-- Es útil para garantizar consistencia en cálculos o reportes.
-- ------------------------------------------------------------
BEGIN;

    LOCK TABLE cuentas IN SHARE MODE;
    -- Otras sesiones pueden leer, pero NO pueden hacer ninguno de los siguientes:
    -- INSERT, UPDATE ni DELETE hasta que un hagamos COMMIT.

    SELECT COUNT(*), SUM(saldo) FROM cuentas;
    -- El resultado es consistente: nadie puede modificar nada
    -- la tabla mientras esta transacción esté activa.

COMMIT;
-- Al confirmar, el bloqueo se libera.


-- ------------------------------------------------------------
-- EJEMPLO 2: ROW EXCLUSIVE MODE
-- Se usa al modificar filas. Permite que otras sesiones
-- escriban en filas distintas al mismo tiempo.
-- ------------------------------------------------------------
BEGIN;

    LOCK TABLE cuentas IN ROW EXCLUSIVE MODE;
    -- Indicamos explícitamente que vamos a modificar la tabla.

    UPDATE cuentas
    SET saldo = saldo - 100
    WHERE cuenta_id = 1;
    -- Solo se bloquea la fila cuenta_id = 1.
    -- Otras sesiones pueden modificar filas diferentes.
	
    --siempre confirmar
COMMIT;


-- ------------------------------------------------------------
-- EJEMPLO 3: ACCESS EXCLUSIVE MODE
-- El más restrictivo. Nadie puede leer ni escribir
-- mientras esta transacción esté activa.
-- ------------------------------------------------------------
BEGIN;

    LOCK TABLE cuentas IN ACCESS EXCLUSIVE MODE;
    -- Ninguna otra sesión puede hacer SELECT, INSERT,
    -- UPDATE ni DELETE sobre cuentas hasta el COMMIT.

    UPDATE cuentas
    SET saldo = 0
    WHERE saldo < 0;
    -- Corrige saldos negativos.

    DELETE FROM cuentas
    WHERE titular = 'Cuenta Cancelada';
    -- Elimina cuentas canceladas.

select * from cuentas; 
COMMIT;
-- Al liberar el bloqueo, la tabla vuelve a ser accesible.

