-- FlowNodeConfig seed/update for Core_02_2 RDPM_4.
-- Updates or inserts the route and grading rows supplied by the user.
-- This is a draft only; it has not been executed against a database.
-- Extra branch rows outside the supplied list are intentionally not deleted.

DECLARE @Desired TABLE (
    node_id NVARCHAR(50) NOT NULL,
    branch_index INT NOT NULL,
    threshold_value NVARCHAR(200) NOT NULL,
    [operator] NVARCHAR(50) NOT NULL,
    remark NVARCHAR(200) NOT NULL,
    true_value NVARCHAR(100) NOT NULL,
    memo NVARCHAR(200) NOT NULL,
    parameter_remark NVARCHAR(200) NOT NULL,
    next_node_id NVARCHAR(50) NOT NULL,
    PRIMARY KEY (node_id, branch_index)
);

INSERT INTO @Desired VALUES
(N'Core_02_2:1-1', 1, N'', N'', N'S2/S2A/S3/YM/KF', N'', N'判斷廠區', N'', N'Core_02_2:2-1'),
(N'Core_02_2:1-1', 2, N'', N'', N'H3', N'', N'判斷廠區', N'', N'Core_02_2:2-2'),
(N'Core_02_2:2-1', 1, N'', N'', N'空白或N/A', N'M', N'判斷大銅面面積', N'', N''),
(N'Core_02_2:2-1', 2, N'', N'', N'>40', N'P+', N'判斷大銅面面積', N'', N''),
(N'Core_02_2:2-1', 3, N'', N'', N'<=40', N'M', N'判斷大銅面面積', N'', N''),
(N'Core_02_2:2-1', 4, N'', N'', N'非數字', N'?', N'判斷大銅面面積', N'', N''),
(N'Core_02_2:2-2', 1, N'', N'', N'大銅面面積為0且除氣孔空白', N'M', N'判斷大銅面面積', N'', N''),
(N'Core_02_2:2-2', 2, N'', N'', N'大銅面面積為0且除氣孔有值', N'P+', N'判斷大銅面面積', N'', N''),
(N'Core_02_2:2-2', 3, N'', N'', N'非ABF材料', N'P+', N'判斷大銅面面積', N'', N'');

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

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
