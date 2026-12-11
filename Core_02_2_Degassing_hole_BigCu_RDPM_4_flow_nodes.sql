-- FlowNodeConfig update for Core_02_2 RDPM_4.
-- The six-row matrix below is the maintainable source for ABF material/area grades.
-- The third-level node classifies ABF Type, then routes to a fourth-level area node per type.
-- Consecutive area bands with the same grade are merged into one fourth-level branch.
-- The decision node labels are stored in memo; ABF type and area-range labels are stored in remark.
-- Area ranges use inclusive lower and exclusive upper bounds. threshold_value, operator, and
-- parameter_remark remain blank for the ABF type and area rows.
-- Obsolete ABF type branches and fourth-level area nodes are removed during the update.
-- Draft only: this script has not been executed against a database.

DECLARE @Desired TABLE (
    node_id NVARCHAR(50) NOT NULL,
    branch_index INT NOT NULL,
    threshold_value NVARCHAR(100) NOT NULL,
    [operator] NVARCHAR(50) NOT NULL,
    remark NVARCHAR(200) NOT NULL,
    true_value NVARCHAR(100) NOT NULL,
    memo NVARCHAR(200) NOT NULL,
    parameter_remark NVARCHAR(200) NOT NULL,
    next_node_id NVARCHAR(50) NOT NULL,
    PRIMARY KEY (node_id, branch_index)
);

DECLARE @AreaMatrix TABLE (
    band_order INT NOT NULL PRIMARY KEY,
    low_bound NVARCHAR(10) NOT NULL,
    upper_bound NVARCHAR(10) NOT NULL,
    GX3 NVARCHAR(10) NOT NULL,
    GX13R NVARCHAR(10) NOT NULL,
    GZ41 NVARCHAR(10) NOT NULL,
    NX04H NVARCHAR(10) NOT NULL,
    GL102 NVARCHAR(10) NOT NULL,
    GL107 NVARCHAR(10) NOT NULL,
    GL114 NVARCHAR(10) NOT NULL,
    GXT31 NVARCHAR(10) NOT NULL,
    GX92 NVARCHAR(10) NOT NULL
);

-- Matrix values are arranged like the supplied image: one row per area band.
INSERT INTO @AreaMatrix VALUES
(1, N'0',   N'30',  N'M',  N'M',  N'M',  N'M',  N'M',  N'M',  N'M',  N'M',  N'M'),
(2, N'30',  N'60',  N'P+', N'P+', N'P+', N'P+', N'M',  N'M',  N'M',  N'M',  N'M'),
(3, N'60',  N'70',  N'P+', N'P+', N'P+', N'P+', N'P+', N'P+', N'P+', N'M',  N'M'),
(4, N'70',  N'90',  N'P+', N'P+', N'P+', N'P+', N'P+', N'P+', N'P+', N'P+', N'M'),
(5, N'90',  N'100', N'P+', N'P+', N'P+', N'P+', N'P+', N'P+', N'P+', N'P+', N'P+'),
(6, N'100', N'*',   N'P+', N'P+', N'P+', N'P+', N'P+', N'P+', N'P+', N'P+', N'P+');

-- Factory routes and the fixed exceptional cases.
INSERT INTO @Desired VALUES
(N'Core_02_2:1-1', 1, N'', N'', N'S2/S2A/S3/YM/KF', N'', N'判斷廠區', N'', N'Core_02_2:2-1'),
(N'Core_02_2:1-1', 2, N'', N'', N'H3', N'', N'判斷廠區', N'', N'Core_02_2:2-2'),
(N'Core_02_2:2-1', 1, N'', N'', N'空白或N/A', N'M', N'判斷大銅面面積', N'', N''),
(N'Core_02_2:2-1', 2, N'', N'', N'>40', N'P+', N'判斷大銅面面積', N'', N''),
(N'Core_02_2:2-1', 3, N'', N'', N'<=40', N'M', N'判斷大銅面面積', N'', N''),
(N'Core_02_2:2-1', 4, N'', N'', N'非數字', N'?', N'判斷大銅面面積', N'', N''),
(N'Core_02_2:2-2', 1, N'', N'', N'大銅面面積為0且除氣孔空白', N'M', N'判斷大銅面面積', N'', N''),
(N'Core_02_2:2-2', 2, N'', N'', N'大銅面面積為0且除氣孔有值', N'P+', N'判斷大銅面面積', N'', N''),
(N'Core_02_2:2-2', 4, N'', N'', N'ABF Type', N'', N'判斷ABF Type', N'', N'Core_02_2:3-1');

;WITH Materials AS (
    SELECT material.material_order, material.material_name
    FROM (VALUES
        (1, N'GX3'), (2, N'GX13R'), (3, N'GZ41'),
        (4, N'NX04H'), (5, N'GL102'), (6, N'GL107'),
        (7, N'GL114'), (8, N'GXT31'), (9, N'GX92')
    ) AS material(material_order, material_name)
)
INSERT INTO @Desired
    (node_id, branch_index, threshold_value, [operator], remark, true_value, memo, parameter_remark, next_node_id)
SELECT N'Core_02_2:3-1', material_order,
       N'', N'', material_name, N'', N'判斷ABF Type', N'',
       CONCAT(N'Core_02_2:4-', material_order)
FROM Materials;

INSERT INTO @Desired
    (node_id, branch_index, threshold_value, [operator], remark, true_value, memo, parameter_remark, next_node_id)
VALUES (N'Core_02_2:3-1', 10, N'', N'', N'非ABF材料', N'P+', N'判斷ABF Type', N'', N'');

;WITH MatrixCells AS (
    SELECT matrix.band_order, matrix.low_bound, matrix.upper_bound,
           cell.material_order, cell.material_name, cell.grade
    FROM @AreaMatrix AS matrix
    CROSS APPLY (VALUES
        (1, N'GX3',   matrix.GX3),
        (2, N'GX13R', matrix.GX13R),
        (3, N'GZ41',  matrix.GZ41),
        (4, N'NX04H', matrix.NX04H),
        (5, N'GL102', matrix.GL102),
        (6, N'GL107', matrix.GL107),
        (7, N'GL114', matrix.GL114),
        (8, N'GXT31', matrix.GXT31),
        (9, N'GX92',  matrix.GX92)
    ) AS cell(material_order, material_name, grade)
),
TaggedCells AS (
    SELECT *, band_order - ROW_NUMBER() OVER (
        PARTITION BY material_order, grade ORDER BY band_order
    ) AS consecutive_group
    FROM MatrixCells
),
GroupedRanges AS (
    SELECT material_order, material_name, grade, consecutive_group,
           MIN(band_order) AS first_band, MAX(band_order) AS last_band
    FROM TaggedCells
    GROUP BY material_order, material_name, grade, consecutive_group
),
MergedRanges AS (
    SELECT grouped.material_order, grouped.material_name, grouped.grade,
           grouped.first_band,
           first_row.low_bound,
           last_row.upper_bound,
           ROW_NUMBER() OVER (PARTITION BY grouped.material_order ORDER BY grouped.first_band) AS branch_index
    FROM GroupedRanges AS grouped
    JOIN @AreaMatrix AS first_row ON first_row.band_order = grouped.first_band
    JOIN @AreaMatrix AS last_row ON last_row.band_order = grouped.last_band
)
INSERT INTO @Desired
    (node_id, branch_index, threshold_value, [operator], remark, true_value, memo, parameter_remark, next_node_id)
SELECT CONCAT(N'Core_02_2:4-', material_order), branch_index,
       N'', N'',
       CASE WHEN upper_bound = N'*' THEN CONCAT(N'>=', low_bound)
            ELSE CONCAT(low_bound, N'~<', upper_bound) END,
       grade, material_name, N'', N''
FROM MergedRanges;

SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT target.node_id, target.branch_index
        FROM [TPLM].[dbo].[FlowNodeConfig] AS target
        JOIN @Desired AS desired
          ON desired.node_id = target.node_id
         AND desired.branch_index = target.branch_index
        GROUP BY target.node_id, target.branch_index
        HAVING COUNT(*) > 1
    )
        THROW 50201, 'Duplicate FlowNodeConfig rows found for a desired node/branch; review before updating.', 1;

    UPDATE target
       SET threshold_value = desired.threshold_value,
           [operator] = desired.[operator],
           remark = desired.remark,
           [True] = desired.true_value,
           memo = desired.memo,
           parameter_remark = desired.parameter_remark,
           next_node_id = desired.next_node_id
    FROM [TPLM].[dbo].[FlowNodeConfig] AS target
    JOIN @Desired AS desired
      ON desired.node_id = target.node_id
     AND desired.branch_index = target.branch_index;

    INSERT INTO [TPLM].[dbo].[FlowNodeConfig]
        (node_id, branch_index, threshold_value, [operator], remark, [True], memo, parameter_remark, next_node_id)
    SELECT desired.node_id, desired.branch_index, desired.threshold_value, desired.[operator],
           desired.remark, desired.true_value, desired.memo, desired.parameter_remark, desired.next_node_id
    FROM @Desired AS desired
    WHERE NOT EXISTS (
        SELECT 1
        FROM [TPLM].[dbo].[FlowNodeConfig] AS target
        WHERE target.node_id = desired.node_id
          AND target.branch_index = desired.branch_index
    );

    -- Remove obsolete branch-3 type checks, stale routes, and obsolete fourth-level area rows.
    DELETE target
    FROM [TPLM].[dbo].[FlowNodeConfig] AS target
    WHERE (
            (target.node_id = N'Core_02_2:2-2' AND (target.branch_index = 3 OR target.branch_index >= 5))
            OR target.node_id LIKE N'Core[_]02[_]2:3-%'
            OR target.node_id LIKE N'Core[_]02[_]2:4-%'
          )
      AND NOT EXISTS (
          SELECT 1 FROM @Desired AS desired
          WHERE desired.node_id = target.node_id
            AND desired.branch_index = target.branch_index
      );

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
