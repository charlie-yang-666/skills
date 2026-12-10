-- Route the existing catch-all factory branch to S3 and seed S3 outputs.
-- This updates only Core_02_1:1-1 branch 3 and Core_02_1:2-3.

DECLARE @S3Branches TABLE (
    branch_index INT,
    remark NVARCHAR(200),
    true_value NVARCHAR(100)
);

INSERT INTO @S3Branches VALUES
(1, N'無除氣孔資料', N'P+'),
(2, N'N/A', N'P+'),
(3, N'其它格式', N'P+'),
(4, N'100<=面積<=200', N'M'),
(5, N'面積<100', N'P+'),
(6, N'面積>200', N'P+'),
(7, N'layerA空白', N'M');

SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF NOT EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_02_1:1-1'
          AND branch_index = 3
          AND remark IN (N'其它', N'S3')
          AND next_node_id = N'Core_02_1:2-3'
    )
        THROW 50041, 'Expected the current other/S3 route to Core_02_1:2-3 was not found.', 1;

    IF (
        SELECT COUNT(*) FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_02_1:2-3' AND branch_index IN (1, 2, 3, 4, 5)
    ) <> 5
        THROW 50042, 'Expected all five existing Core_02_1:2-3 branches.', 1;

    IF EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_02_1:2-3' AND branch_index IN (6, 7)
    )
        THROW 50043, 'Core_02_1:2-3 branch 6 or 7 already exists. Review before applying this script.', 1;

    UPDATE target
       SET [True] = source.true_value,
           remark = source.remark,
           memo = N'判斷Degassing hole',
           parameter_remark = N'',
           threshold_value = ISNULL(target.threshold_value, N''),
           [operator] = ISNULL(target.[operator], N''),
           next_node_id = ISNULL(target.next_node_id, N'')
    FROM [TPLM].[dbo].[FlowNodeConfig] AS target
    JOIN @S3Branches AS source ON source.branch_index = target.branch_index
    WHERE target.node_id = N'Core_02_1:2-3'
      AND target.branch_index IN (1, 2, 3, 4, 5);

    IF @@ROWCOUNT <> 5
        THROW 50044, 'Expected to update exactly five existing S3 result branches.', 1;

    INSERT INTO [TPLM].[dbo].[FlowNodeConfig]
        (node_id, branch_index, threshold_value, [operator], remark, [True], memo, parameter_remark, next_node_id)
    SELECT N'Core_02_1:2-3', source.branch_index, N'', N'', source.remark,
           source.true_value, N'判斷Degassing hole', N'', N''
    FROM @S3Branches AS source
    WHERE source.branch_index IN (6, 7);

    UPDATE [TPLM].[dbo].[FlowNodeConfig]
       SET remark = N'S3'
     WHERE node_id = N'Core_02_1:1-1'
       AND branch_index = 3
       AND remark = N'其它';

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
