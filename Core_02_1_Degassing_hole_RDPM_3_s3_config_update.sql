-- Reconcile the existing S3 node (branches 1-7) to the supplied FlowNodeConfig rules.
-- Missing Degassing hole data is handled by backend branch 3 (其它格式), not a new branch.
-- This script updates existing rows only; it does not insert or delete FlowNodeConfig rows.
-- Existing branch 1 is not deleted; its remark/TRUE value are left unchanged pending approval to remove/relabel it.

DECLARE @S3Branches TABLE (
    branch_index INT PRIMARY KEY,
    remark NVARCHAR(200),
    true_value NVARCHAR(100)
);

INSERT INTO @S3Branches VALUES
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
        THROW 50041, 'Expected the S3 route to Core_02_1:2-3 was not found.', 1;

    IF (
        SELECT COUNT(*) FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_02_1:2-3' AND branch_index BETWEEN 1 AND 7
    ) <> 7
        THROW 50042, 'Expected all seven Core_02_1:2-3 branches to already exist; no rows were changed.', 1;

    UPDATE target
       SET [True] = source.true_value,
           remark = source.remark,
           memo = N'判斷Degassing hole',
           parameter_remark = N'',
           threshold_value = N'',
           [operator] = N'',
           next_node_id = N''
    FROM [TPLM].[dbo].[FlowNodeConfig] AS target
    JOIN @S3Branches AS source ON source.branch_index = target.branch_index
    WHERE target.node_id = N'Core_02_1:2-3';

    IF @@ROWCOUNT <> 6
        THROW 50043, 'Expected to update exactly six S3 branches (2-7).', 1;

    UPDATE [TPLM].[dbo].[FlowNodeConfig]
       SET memo = N'判斷Degassing hole'
     WHERE node_id = N'Core_02_1:2-3'
       AND branch_index = 1;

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
