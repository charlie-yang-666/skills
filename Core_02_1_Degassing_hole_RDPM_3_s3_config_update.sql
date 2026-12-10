-- Convert the former catch-all route into S3 and split the S3 decisions
-- across narrower, linked FlowNodeConfig nodes for a more readable tree.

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
        THROW 50041, 'Expected the other/S3 factory route to Core_02_1:2-3 was not found.', 1;

    IF NOT EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_02_1:2-3' AND branch_index = 1
    ) OR NOT EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_02_1:2-3' AND branch_index = 2
    )
        THROW 50042, 'Expected the first two existing Core_02_1:2-3 branches.', 1;

    IF EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id IN (N'Core_02_1:2-5', N'Core_02_1:2-6', N'Core_02_1:2-7')
    )
        THROW 50043, 'One or more proposed S3 decision nodes already exist. Review before applying this script.', 1;

    UPDATE [TPLM].[dbo].[FlowNodeConfig]
       SET remark = N'S3',
           threshold_value = ISNULL(threshold_value, N''),
           [operator] = ISNULL([operator], N''),
           next_node_id = ISNULL(next_node_id, N''),
           parameter_remark = N''
     WHERE node_id = N'Core_02_1:1-1'
       AND branch_index = 3;

    UPDATE [TPLM].[dbo].[FlowNodeConfig]
       SET threshold_value = N'',
           [operator] = N'',
           remark = N'layerA空白',
           [True] = N'M',
           memo = N'S3：判斷layerA是否空白',
           parameter_remark = N'',
           next_node_id = N''
     WHERE node_id = N'Core_02_1:2-3' AND branch_index = 1;

    UPDATE [TPLM].[dbo].[FlowNodeConfig]
       SET threshold_value = N'',
           [operator] = N'',
           remark = N'layerA有文字',
           [True] = N'',
           memo = N'S3：判斷layerA是否空白',
           parameter_remark = N'',
           next_node_id = N'Core_02_1:2-5'
     WHERE node_id = N'Core_02_1:2-3' AND branch_index = 2;

    DELETE FROM [TPLM].[dbo].[FlowNodeConfig]
     WHERE node_id = N'Core_02_1:2-3' AND branch_index NOT IN (1, 2);

    INSERT INTO [TPLM].[dbo].[FlowNodeConfig]
        (node_id, branch_index, threshold_value, [operator], remark, [True], memo, parameter_remark, next_node_id)
    VALUES
        (N'Core_02_1:2-5', 1, N'', N'', N'數字（圓孔）', N'', N'S3：判斷structure格式', N'', N'Core_02_1:2-6'),
        (N'Core_02_1:2-5', 2, N'', N'', N'數字x數字（矩形）', N'', N'S3：判斷structure格式', N'', N'Core_02_1:2-6'),
        (N'Core_02_1:2-5', 3, N'', N'', N'其它格式', N'P+', N'S3：判斷structure格式', N'', N''),
        (N'Core_02_1:2-6', 1, N'', N'', N'面積>200', N'P+', N'S3：判斷面積是否大於200', N'', N''),
        (N'Core_02_1:2-6', 2, N'', N'', N'面積<=200', N'', N'S3：判斷面積是否大於200', N'', N'Core_02_1:2-7'),
        (N'Core_02_1:2-7', 1, N'', N'', N'面積>=100', N'M', N'S3：判斷面積是否大於等於100', N'', N''),
        (N'Core_02_1:2-7', 2, N'', N'', N'面積<100', N'P+', N'S3：判斷面積是否大於等於100', N'', N'');

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
