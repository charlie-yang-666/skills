-- Group H3 and KF into one factory branch, remove obsolete KF-only nodes,
-- and replace NULLs in the shared rows with empty strings. Safe to rerun.

SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF NOT EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_01:1-1'
          AND branch_index = 2
          AND remark IN (N'H3', N'H3/KF')
          AND next_node_id = N'Core_01:5-1'
    )
        THROW 50021, 'Expected the H3 route from Core_01:1-1 to shared node Core_01:5-1 was not found.', 1;

    IF EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_01:1-1'
          AND branch_index = 3
          AND (ISNULL(remark, N'') <> N'KF' OR ISNULL(next_node_id, N'') <> N'Core_01:5-1')
    )
        THROW 50022, 'Core_01:1-1 branch 3 is not the expected KF route to Core_01:5-1.', 1;

    IF NOT EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_01:5-1' AND branch_index = 1
    ) OR NOT EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_01:6-1' AND branch_index = 1
    ) OR NOT EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_01:7-1' AND branch_index = 1
    )
        THROW 50023, 'The shared H3/KF nodes Core_01:5-1 through Core_01:7-1 are incomplete.', 1;

    IF EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE next_node_id IN (N'Core_01:8-1', N'Core_01:9-1', N'Core_01:10-1')
          AND node_id NOT IN (N'Core_01:8-1', N'Core_01:9-1', N'Core_01:10-1')
    )
        THROW 50024, 'Other flow nodes still reference Core_01:8-1 through Core_01:10-1. Review before deleting.', 1;

    UPDATE [TPLM].[dbo].[FlowNodeConfig]
       SET remark = N'H3/KF'
     WHERE node_id = N'Core_01:1-1'
       AND branch_index = 2
       AND remark = N'H3';

    IF @@ROWCOUNT > 1
        THROW 50025, 'More than one H3 branch was found.', 1;

    DELETE FROM [TPLM].[dbo].[FlowNodeConfig]
     WHERE node_id = N'Core_01:1-1'
       AND branch_index = 3
       AND remark = N'KF'
       AND next_node_id = N'Core_01:5-1';

    IF @@ROWCOUNT > 1
        THROW 50026, 'More than one KF factory branch was found.', 1;

    DELETE FROM [TPLM].[dbo].[FlowNodeConfig] WHERE node_id = N'Core_01:8-1';
    DELETE FROM [TPLM].[dbo].[FlowNodeConfig] WHERE node_id = N'Core_01:9-1';
    DELETE FROM [TPLM].[dbo].[FlowNodeConfig] WHERE node_id = N'Core_01:10-1';

    UPDATE [TPLM].[dbo].[FlowNodeConfig]
       SET parameter_remark = N'',
           threshold_value = ISNULL(threshold_value, N''),
           [operator] = ISNULL([operator], N''),
           next_node_id = ISNULL(next_node_id, N'')
     WHERE node_id IN (N'Core_01:5-1', N'Core_01:6-1', N'Core_01:7-1');

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
