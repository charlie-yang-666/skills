-- FlowNodeConfig update for Core_02_2 RDPM_4.
-- The six-row matrix below is the maintainable source for ABF material/area grades.
-- H3/KF decision paths are independent: layer -> blank layerA -> ABF-list yes/no -> type -> area.
-- Adjacent equal grades merge; each material has its own N/A Degassing Hole decision node.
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

DECLARE @KFAreaMatrix TABLE (
    band_order INT NOT NULL PRIMARY KEY,
    low_bound NVARCHAR(10) NOT NULL,
    upper_bound NVARCHAR(10) NOT NULL,
    GL102 NVARCHAR(10) NOT NULL,
    GL107 NVARCHAR(10) NOT NULL,
    GXT31GCP NVARCHAR(10) NOT NULL
);

-- KF CSV blank cells are merged ranges: M below 60 mm2; P+ from 60 mm2 and above.
INSERT INTO @KFAreaMatrix VALUES
(1, N'0',   N'30',  N'M',  N'M',  N'M'),
(2, N'30',  N'60',  N'M',  N'M',  N'M'),
(3, N'60',  N'70',  N'P+', N'P+', N'P+'),
(4, N'70',  N'90',  N'P+', N'P+', N'P+'),
(5, N'90',  N'100', N'P+', N'P+', N'P+'),
(6, N'100', N'*',   N'P+', N'P+', N'P+');

-- Factory routes and the fixed exceptional cases.
INSERT INTO @Desired VALUES
(N'Core_02_2:1-1', 1, N'', N'', N'S2/S2A/S3/YM', N'', N'判斷廠區', N'', N'Core_02_2:2-1'),
(N'Core_02_2:1-1', 2, N'', N'', N'H3', N'', N'判斷廠區', N'', N'Core_02_2:2-2'),
(N'Core_02_2:1-1', 3, N'', N'', N'KF', N'', N'判斷廠區', N'', N'Core_02_2:2-3'),
(N'Core_02_2:2-1', 1, N'', N'', N'空白或N/A', N'M', N'判斷大銅面面積', N'', N''),
(N'Core_02_2:2-1', 2, N'', N'', N'>40', N'P+', N'判斷大銅面面積', N'', N''),
(N'Core_02_2:2-1', 3, N'', N'', N'<=40', N'M', N'判斷大銅面面積', N'', N''),
(N'Core_02_2:2-1', 4, N'', N'', N'非數字', N'?', N'判斷大銅面面積', N'', N''),
(N'Core_02_2:2-2', 1, N'', N'', N'2L~50L偶數', N'', N'判斷Structure層別', N'', N'Core_02_2:3-1'),
(N'Core_02_2:2-3', 1, N'', N'', N'2L~50L偶數', N'', N'判斷Structure層別', N'', N'Core_02_2:3-2');

INSERT INTO @Desired
    (node_id, branch_index, threshold_value, [operator], remark, true_value, memo, parameter_remark, next_node_id)
VALUES
    (N'Core_02_2:3-1', 1, N'', N'', N'空白', N'M', N'判斷layerA是否空白', N'', N''),
    (N'Core_02_2:3-1', 2, N'', N'', N'非空白', N'', N'判斷layerA是否空白', N'', N'Core_02_2:4-1'),
    (N'Core_02_2:4-1', 1, N'', N'', N'有在ABF Type表上', N'', N'判斷ABF Type清單', N'', N'Core_02_2:5-1'),
    (N'Core_02_2:4-1', 2, N'', N'', N'不在ABF Type表上', N'P+', N'判斷ABF Type清單', N'', N''),
    (N'Core_02_2:3-2', 1, N'', N'', N'空白', N'M', N'判斷layerA是否空白', N'', N''),
    (N'Core_02_2:3-2', 2, N'', N'', N'非空白', N'', N'判斷layerA是否空白', N'', N'Core_02_2:4-2'),
    (N'Core_02_2:4-2', 1, N'', N'', N'有在ABF Type表上', N'', N'判斷ABF Type清單', N'', N'Core_02_2:5-2'),
    (N'Core_02_2:4-2', 2, N'', N'', N'不在ABF Type表上', N'P+', N'判斷ABF Type清單', N'', N'');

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
SELECT N'Core_02_2:5-1', material_order,
       N'', N'', material_name, N'', N'判斷ABF Type', N'',
       CONCAT(N'Core_02_2:6-', material_order)
FROM Materials;

;WITH KFMaterials AS (
    SELECT material.material_order, material.material_name
    FROM (VALUES
        (1, N'GL102'),
        (2, N'GL107'),
        (3, N'GXT31GCP')
    ) AS material(material_order, material_name)
)
INSERT INTO @Desired
    (node_id, branch_index, threshold_value, [operator], remark, true_value, memo, parameter_remark, next_node_id)
SELECT N'Core_02_2:5-2', material_order,
       N'', N'', material_name, N'', N'判斷ABF Type', N'',
       CONCAT(N'Core_02_2:8-', material_order)
FROM KFMaterials;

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
SELECT CONCAT(N'Core_02_2:6-', material_order), branch_index,
       N'', N'',
       CASE WHEN upper_bound = N'*' THEN CONCAT(N'>=', low_bound)
            ELSE CONCAT(low_bound, N'~<', upper_bound) END,
       grade, material_name, N'', N''
FROM MergedRanges;

;WITH KFMatrixCells AS (
    SELECT matrix.band_order, matrix.low_bound, matrix.upper_bound,
           cell.material_order, cell.material_name, cell.grade
    FROM @KFAreaMatrix AS matrix
    CROSS APPLY (VALUES
        (1, N'GL102', matrix.GL102),
        (2, N'GL107', matrix.GL107),
        (3, N'GXT31GCP', matrix.GXT31GCP)
    ) AS cell(material_order, material_name, grade)
),
KFTaggedCells AS (
    SELECT *, band_order - ROW_NUMBER() OVER (
        PARTITION BY material_order, grade ORDER BY band_order
    ) AS consecutive_group
    FROM KFMatrixCells
),
KFGroupedRanges AS (
    SELECT material_order, material_name, grade, consecutive_group,
           MIN(band_order) AS first_band, MAX(band_order) AS last_band
    FROM KFTaggedCells
    GROUP BY material_order, material_name, grade, consecutive_group
),
KFMergedRanges AS (
    SELECT grouped.material_order, grouped.material_name, grouped.grade,
           grouped.first_band, first_row.low_bound, last_row.upper_bound,
           ROW_NUMBER() OVER (PARTITION BY grouped.material_order ORDER BY grouped.first_band) AS branch_index
    FROM KFGroupedRanges AS grouped
    JOIN @KFAreaMatrix AS first_row ON first_row.band_order = grouped.first_band
    JOIN @KFAreaMatrix AS last_row ON last_row.band_order = grouped.last_band
)
INSERT INTO @Desired
    (node_id, branch_index, threshold_value, [operator], remark, true_value, memo, parameter_remark, next_node_id)
SELECT CONCAT(N'Core_02_2:8-', material_order), branch_index,
       N'', N'',
       CASE WHEN upper_bound = N'*' THEN CONCAT(N'>=', low_bound)
            ELSE CONCAT(low_bound, N'~<', upper_bound) END,
       grade, material_name, N'', N''
FROM KFMergedRanges;

;WITH KFMaterials AS (
    SELECT material.material_order, material.material_name
    FROM (VALUES (1, N'GL102'), (2, N'GL107'), (3, N'GXT31GCP'))
        AS material(material_order, material_name)
),
AreaCounts AS (
    SELECT node_id, MAX(branch_index) AS last_area_branch
    FROM @Desired
    WHERE node_id LIKE N'Core[_]02[_]2:8-%'
    GROUP BY node_id
)
INSERT INTO @Desired
    (node_id, branch_index, threshold_value, [operator], remark, true_value, memo, parameter_remark, next_node_id)
SELECT CONCAT(N'Core_02_2:8-', material.material_order),
       areas.last_area_branch + special.branch_offset,
       N'', N'', special.remark, special.true_value, material.material_name, N'',
       CASE WHEN special.branch_offset = 1 THEN CONCAT(N'Core_02_2:9-', material.material_order) ELSE N'' END
FROM KFMaterials AS material
JOIN AreaCounts AS areas
  ON areas.node_id = CONCAT(N'Core_02_2:8-', material.material_order)
CROSS APPLY (VALUES
    (1, N'N/A or N.A.', N''),
    (2, N'其他', N'?')
) AS special(branch_offset, remark, true_value);

;WITH KFMaterials AS (
    SELECT material.material_order
    FROM (VALUES (1), (2), (3)) AS material(material_order)
)
INSERT INTO @Desired
    (node_id, branch_index, threshold_value, [operator], remark, true_value, memo, parameter_remark, next_node_id)
SELECT CONCAT(N'Core_02_2:9-', material_order), hole.branch_index,
       N'', N'', hole.remark, hole.true_value, N'判斷Degassing Hole(um)', N'', N''
FROM KFMaterials
CROSS APPLY (VALUES
    (1, N'N/A or N.A.', N'M'),
    (2, N'不為N/A且不為N.A.', N'P+')
) AS hole(branch_index, remark, true_value);

;WITH Materials AS (
    SELECT material.material_order, material.material_name
    FROM (VALUES
        (1, N'GX3'), (2, N'GX13R'), (3, N'GZ41'),
        (4, N'NX04H'), (5, N'GL102'), (6, N'GL107'),
        (7, N'GL114'), (8, N'GXT31'), (9, N'GX92')
    ) AS material(material_order, material_name)
),
AreaCounts AS (
    SELECT node_id, MAX(branch_index) AS last_area_branch
    FROM @Desired
    WHERE node_id LIKE N'Core[_]02[_]2:6-%'
    GROUP BY node_id
)
INSERT INTO @Desired
    (node_id, branch_index, threshold_value, [operator], remark, true_value, memo, parameter_remark, next_node_id)
SELECT CONCAT(N'Core_02_2:6-', material.material_order),
       areas.last_area_branch + special.branch_offset,
       N'', N'', special.remark, special.true_value, material.material_name, N'', special.next_node_id
FROM Materials AS material
JOIN AreaCounts AS areas
  ON areas.node_id = CONCAT(N'Core_02_2:6-', material.material_order)
CROSS APPLY (VALUES
    (1, N'N/A or N.A.', N'', CONCAT(N'Core_02_2:7-', material.material_order)),
    (2, N'其他', N'?', N'')
) AS special(branch_offset, remark, true_value, next_node_id);

;WITH Materials AS (
    SELECT material.material_order
    FROM (VALUES (1), (2), (3), (4), (5), (6), (7), (8), (9)) AS material(material_order)
)
INSERT INTO @Desired
    (node_id, branch_index, threshold_value, [operator], remark, true_value, memo, parameter_remark, next_node_id)
SELECT CONCAT(N'Core_02_2:7-', material_order), hole.branch_index,
       N'', N'', hole.remark, hole.true_value, N'判斷Degassing Hole(um)', N'', N''
FROM Materials
CROSS APPLY (VALUES
    (1, N'N/A or N.A.', N'M'),
    (2, N'不為N/A且不為N.A.', N'P+')
) AS hole(branch_index, remark, true_value);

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

    -- Remove stale H3/KF route, membership, type, area, and hole-check rows not in this version.
    DELETE target
    FROM [TPLM].[dbo].[FlowNodeConfig] AS target
    WHERE (
            target.node_id = N'Core_02_2:2-2'
            OR target.node_id = N'Core_02_2:2-3'
            OR target.node_id LIKE N'Core[_]02[_]2:3-%'
            OR target.node_id LIKE N'Core[_]02[_]2:4-%'
            OR target.node_id LIKE N'Core[_]02[_]2:5-%'
            OR target.node_id LIKE N'Core[_]02[_]2:6-%'
            OR target.node_id LIKE N'Core[_]02[_]2:7-%'
            OR target.node_id LIKE N'Core[_]02[_]2:8-%'
            OR target.node_id LIKE N'Core[_]02[_]2:9-%'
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
