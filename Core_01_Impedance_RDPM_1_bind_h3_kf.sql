-- Apply this migration if the earlier separate-node setup was already run.
-- Group H3 and KF on Core_01:1-1 branch 2, route that branch to the shared
-- Core_01:5-1 through Core_01:7-1 path, remove the KF-only branch, then delete
-- unused KF-only nodes Core_01:8-1 through Core_01:10-1.

SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF NOT EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_01:1-1'
          AND branch_index = 2
          AND remark = N'H3'
          AND next_node_id = N'Core_01:5-1'
    )
        THROW 50011, 'Expected the H3 route from Core_01:1-1 to Core_01:5-1 was not found.', 1;

    IF NOT EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_01:1-1'
          AND branch_index = 3
          AND remark = N'KF'
          AND next_node_id = N'Core_01:8-1'
    )
        THROW 50012, 'Expected the KF route from Core_01:1-1 to Core_01:8-1 was not found.', 1;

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
        THROW 50013, 'The shared H3/KF nodes Core_01:5-1 through Core_01:7-1 are incomplete.', 1;

    IF NOT EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_01:8-1' AND branch_index = 2 AND next_node_id = N'Core_01:9-1'
    ) OR NOT EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_01:9-1' AND branch_index = 1 AND next_node_id = N'Core_01:10-1'
    )
        THROW 50014, 'The expected old KF-only node links were not found. Review before deleting those nodes.', 1;

    UPDATE [TPLM].[dbo].[FlowNodeConfig]
       SET remark = N'H3/KF'
     WHERE node_id = N'Core_01:1-1'
       AND branch_index = 2
       AND remark = N'H3'
       AND next_node_id = N'Core_01:5-1';

    IF @@ROWCOUNT <> 1
        THROW 50015, 'The H3 branch was not updated exactly once.', 1;

    DELETE FROM [TPLM].[dbo].[FlowNodeConfig]
     WHERE node_id = N'Core_01:1-1'
       AND branch_index = 3
       AND remark = N'KF'
       AND next_node_id = N'Core_01:8-1';

    IF @@ROWCOUNT <> 1
        THROW 50016, 'The separate KF branch was not deleted exactly once.', 1;

    IF EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE next_node_id IN (N'Core_01:8-1', N'Core_01:9-1', N'Core_01:10-1')
          AND node_id NOT IN (N'Core_01:8-1', N'Core_01:9-1', N'Core_01:10-1')
    )
        THROW 50017, 'Other flow nodes still reference the KF-only nodes. Review those references before deleting.', 1;

    DELETE FROM [TPLM].[dbo].[FlowNodeConfig] WHERE node_id = N'Core_01:8-1';
    DELETE FROM [TPLM].[dbo].[FlowNodeConfig] WHERE node_id = N'Core_01:9-1';
    DELETE FROM [TPLM].[dbo].[FlowNodeConfig] WHERE node_id = N'Core_01:10-1';

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
