-- Update only the H3-specific result node used by the new 02-1.csv logic.
-- Other factory result nodes are not changed.

SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF (
        SELECT COUNT(*)
        FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_02_1:2-4'
          AND branch_index IN (1, 2, 3, 4, 5)
    ) <> 5
        THROW 50031, 'Expected all five H3 branches on Core_02_1:2-4. No rows were updated.', 1;

    UPDATE [TPLM].[dbo].[FlowNodeConfig]
       SET [True] = CASE branch_index
                        WHEN 1 THEN N'M'
                        WHEN 2 THEN N'P+'
                        WHEN 3 THEN N'P+'
                        WHEN 4 THEN N'D'
                        WHEN 5 THEN N'M'
                    END,
           remark = CASE branch_index
                        WHEN 1 THEN N'面積>=100 um 圓面積'
                        WHEN 2 THEN N'面積<100 um 圓面積'
                        WHEN 3 THEN N'其它格式'
                        WHEN 4 THEN N'N/A或空白'
                        WHEN 5 THEN N'layerA空白'
                    END,
           threshold_value = ISNULL(threshold_value, N''),
           [operator] = ISNULL([operator], N''),
           next_node_id = ISNULL(next_node_id, N'')
     WHERE node_id = N'Core_02_1:2-4'
       AND branch_index IN (1, 2, 3, 4, 5);

    IF @@ROWCOUNT <> 5
        THROW 50032, 'Expected to update exactly five H3 branches.', 1;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
