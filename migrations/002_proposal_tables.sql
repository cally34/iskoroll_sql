USE IskoRollInventory;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- This migration is intended to run once after schema.sql on a clean database.
CREATE TABLE dbo.supplier (
    supplier_id INT IDENTITY(1,1) PRIMARY KEY,
    supplier_name NVARCHAR(100) NOT NULL,
    contact_number VARCHAR(20) NULL,
    address NVARCHAR(255) NULL,
    is_active BIT NOT NULL CONSTRAINT DF_supplier_is_active DEFAULT 1
);
GO

ALTER TABLE dbo.employee
ADD role NVARCHAR(50) NOT NULL
    CONSTRAINT DF_employee_role DEFAULT N'Staff';
GO

ALTER TABLE dbo.inventory_change_request
ADD supplier_id INT NULL
    REFERENCES dbo.supplier(supplier_id);
GO

CREATE TABLE dbo.stock_in (
    stock_in_id INT IDENTITY(1,1) PRIMARY KEY,
    request_id INT NOT NULL UNIQUE REFERENCES dbo.inventory_change_request(request_id),
    supplier_id INT NULL REFERENCES dbo.supplier(supplier_id),
    employee_id INT NOT NULL REFERENCES dbo.employee(employee_id),
    stock_in_date DATETIME2 NOT NULL,
    remarks NVARCHAR(525) NULL
);
GO

CREATE TABLE dbo.stock_in_item (
    stock_in_item_id INT IDENTITY(1,1) PRIMARY KEY,
    stock_in_id INT NOT NULL REFERENCES dbo.stock_in(stock_in_id),
    ingredient_id INT NOT NULL REFERENCES dbo.ingredient(ingredient_id),
    quantity_received DECIMAL(12,3) NOT NULL CHECK (quantity_received > 0)
);
GO

CREATE TABLE dbo.stock_out (
    stock_out_id INT IDENTITY(1,1) PRIMARY KEY,
    request_id INT NOT NULL UNIQUE REFERENCES dbo.inventory_change_request(request_id),
    employee_id INT NOT NULL REFERENCES dbo.employee(employee_id),
    stock_out_date DATETIME2 NOT NULL,
    remarks NVARCHAR(525) NULL
);
GO

CREATE TABLE dbo.stock_out_item (
    stock_out_item_id INT IDENTITY(1,1) PRIMARY KEY,
    stock_out_id INT NOT NULL REFERENCES dbo.stock_out(stock_out_id),
    ingredient_id INT NOT NULL REFERENCES dbo.ingredient(ingredient_id),
    quantity_removed DECIMAL(12,3) NOT NULL CHECK (quantity_removed > 0)
);
GO

/*
  The approval procedure inserts one ledger row per request item in a single
  INSERT statement. This trigger supports multiple items for that one request.
  It deliberately rejects a single INSERT statement containing multiple requests.
*/
CREATE TRIGGER dbo.trg_fill_stock_tables
ON dbo.inventory_ledger
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @request_id INT,
        @transaction_type VARCHAR(9),
        @supplier_id INT,
        @employee_id INT,
        @remarks NVARCHAR(525),
        @stock_header_id INT;

    IF (
        SELECT COUNT(DISTINCT r.request_id)
        FROM inserted AS m
        INNER JOIN dbo.inventory_change_request_item AS ri
            ON ri.request_item_id = m.request_item_id
        INNER JOIN dbo.inventory_change_request AS r
            ON r.request_id = ri.request_id
    ) <> 1
    BEGIN
        THROW 50010, 'A ledger insert must contain items from exactly one request.', 1;
    END;

    SELECT TOP (1)
        @request_id = r.request_id,
        @transaction_type = r.transaction_type,
        @supplier_id = r.supplier_id,
        @employee_id = e.employee_id,
        @remarks = CONCAT_WS(N': ', r.reason, r.remarks)
    FROM inserted AS m
    INNER JOIN dbo.inventory_change_request_item AS ri
        ON ri.request_item_id = m.request_item_id
    INNER JOIN dbo.inventory_change_request AS r
        ON r.request_id = ri.request_id
    INNER JOIN dbo.user_account AS ua
        ON ua.user_id = r.submitted_by_user_id
    INNER JOIN dbo.employee AS e
        ON e.employee_id = ua.employee_id;

    IF @transaction_type = 'STOCK_IN'
    BEGIN
        INSERT INTO dbo.stock_in
            (request_id, supplier_id, employee_id, stock_in_date, remarks)
        VALUES
            (@request_id, @supplier_id, @employee_id, SYSUTCDATETIME(), @remarks);

        SET @stock_header_id = CONVERT(INT, SCOPE_IDENTITY());

        INSERT INTO dbo.stock_in_item
            (stock_in_id, ingredient_id, quantity_received)
        SELECT
            @stock_header_id,
            m.ingredient_id,
            m.resulting_quantity - m.previous_quantity
        FROM inserted AS m;
    END
    ELSE IF @transaction_type = 'STOCK_OUT'
    BEGIN
        INSERT INTO dbo.stock_out
            (request_id, employee_id, stock_out_date, remarks)
        VALUES
            (@request_id, @employee_id, SYSUTCDATETIME(), @remarks);

        SET @stock_header_id = CONVERT(INT, SCOPE_IDENTITY());

        INSERT INTO dbo.stock_out_item
            (stock_out_id, ingredient_id, quantity_removed)
        SELECT
            @stock_header_id,
            m.ingredient_id,
            m.previous_quantity - m.resulting_quantity
        FROM inserted AS m;
    END
    ELSE
    BEGIN
        THROW 50011, 'Unsupported inventory transaction type.', 1;
    END;
END;
GO

GRANT SELECT ON dbo.employee TO app_api;
GRANT SELECT ON dbo.ingredient TO app_api;
GRANT SELECT ON dbo.inventory_change_request TO app_api;
GRANT SELECT ON dbo.inventory_change_request_item TO app_api;
GO
