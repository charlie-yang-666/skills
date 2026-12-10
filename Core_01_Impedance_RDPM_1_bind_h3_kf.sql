-- Apply this migration if the earlier Core_01_Impedance_RDPM_1_flow_nodes.sql
-- version that routed KF to Core_01:8-1 was already run.
-- H3 and KF should both enter the shared Core_01:5-1 path.
-- This leaves the old Core_01:8-1 through Core_01:10-1 rows untouched but
-- unused, avoiding deletion of any output values that may already be edited.

SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF NOT EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_01:1-1'
          AND branch_index = 3
          AND remark = N'KF'
    )
        THROW 50011, 'Expected Core_01:1-1 branch 3 for KF was not found.', 1;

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
        THROW 50012, 'The shared H3 nodes Core_01:5-1 through Core_01:7-1 are incomplete.', 1;

    UPDATE [TPLM].[dbo].[FlowNodeConfig]
       SET next_node_id = N'Core_01:5-1'
     WHERE node_id = N'Core_01:1-1'
       AND branch_index = 3
       AND remark = N'KF';

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
