USE IskoRollInventory;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

BEGIN TRANSACTION;

-- Insert the two categories only if they do not already exist.
IF NOT EXISTS (SELECT 1 FROM dbo.category WHERE category_name = N'Dry Goods')
    INSERT INTO dbo.category (category_name) VALUES (N'Dry Goods');

IF NOT EXISTS (SELECT 1 FROM dbo.category WHERE category_name = N'Dairy and Eggs')
    INSERT INTO dbo.category (category_name) VALUES (N'Dairy and Eggs');

-- Insert sample ingredients only if each ingredient name is not already present.
INSERT INTO dbo.ingredient
    (category_id, ingredient_name, unit_of_measure, minimum_stock_level)
SELECT
    c.category_id,
    v.ingredient_name,
    v.unit_of_measure,
    v.minimum_stock_level
FROM (VALUES
    (N'Dry Goods', N'All-purpose flour', 'kg', CONVERT(DECIMAL(12,3), 5)),
    (N'Dry Goods', N'White sugar', 'kg', CONVERT(DECIMAL(12,3), 3)),
    (N'Dry Goods', N'Cinnamon powder', 'g', CONVERT(DECIMAL(12,3), 200)),
    (N'Dairy and Eggs', N'Butter', 'kg', CONVERT(DECIMAL(12,3), 2)),
    (N'Dairy and Eggs', N'Eggs', 'pcs', CONVERT(DECIMAL(12,3), 30))
) AS v(category_name, ingredient_name, unit_of_measure, minimum_stock_level)
INNER JOIN dbo.category AS c
    ON c.category_name = v.category_name
WHERE NOT EXISTS (
    SELECT 1
    FROM dbo.ingredient AS existing
    WHERE existing.ingredient_name = v.ingredient_name
);

COMMIT TRANSACTION;
GO

SELECT
    i.ingredient_id,
    i.ingredient_name,
    c.category_name,
    i.unit_of_measure,
    i.quantity_on_hand,
    i.minimum_stock_level
FROM dbo.ingredient AS i
INNER JOIN dbo.category AS c
    ON c.category_id = i.category_id
ORDER BY i.ingredient_id;
GO
