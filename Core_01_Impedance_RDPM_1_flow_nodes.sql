-- Separate H3 and KF FlowNodeConfig results so users can customize them
-- independently. This adds Core_01:5-1 through Core_01:10-1; it does not
-- alter the existing legacy nodes Core_01:2-1 through Core_01:4-1.
-- Review node ID availability before running against TPLM.

DECLARE @Nodes TABLE (
    node_id NVARCHAR(100),
    branch_index INT,
    threshold_value NVARCHAR(100),
    [operator] NVARCHAR(50),
    remark NVARCHAR(200),
    true_value NVARCHAR(100),
    memo NVARCHAR(200),
    parameter_remark NVARCHAR(200),
    next_node_id NVARCHAR(100)
);

INSERT INTO @Nodes VALUES
-- H3: special_395 checks
(N'Core_01:5-1', 1, NULL, NULL, N'不為文字', N'P+', N'H3 判斷 special_395', N'special_395', NULL),
(N'Core_01:5-1', 2, NULL, NULL, N'YES',       N'',   N'H3 判斷 special_395', N'special_395', N'Core_01:6-1'),
(N'Core_01:5-1', 3, NULL, NULL, N'NO',        N'M',  N'H3 判斷 special_395', N'special_395', NULL),
(N'Core_01:5-1', 4, NULL, NULL, N'其它',      N'P+', N'H3 判斷 special_395', N'special_395', NULL),
-- H3: special_54 tolerance checks
(N'Core_01:6-1', 1, NULL, NULL, N'>=10',     N'',   N'H3 判斷 Impedance tolerance', N'Impedance (ohm) tolerance', N'Core_01:7-1'),
(N'Core_01:6-1', 2, NULL, NULL, N'<10',      N'P+', N'H3 判斷 Impedance tolerance', N'Impedance (ohm) tolerance', NULL),
(N'Core_01:6-1', 3, NULL, NULL, N'非數字',  N'P+', N'H3 判斷 Impedance tolerance', N'Impedance (ohm) tolerance', NULL),
-- H3: layer checks
(N'Core_01:7-1', 1, NULL, NULL, N'阻抗層空白', N'M',  N'H3 判斷各層材料', N'LAYER', NULL),
(N'Core_01:7-1', 2, NULL, NULL, N'含Core或P.P', N'P+', N'H3 判斷各層材料', N'LAYER', NULL),
(N'Core_01:7-1', 3, NULL, NULL, N'其它',       N'M',  N'H3 判斷各層材料', N'LAYER', NULL),
-- KF: independent special_395 checks
(N'Core_01:8-1', 1, NULL, NULL, N'不為文字', N'P+', N'KF 判斷 special_395', N'special_395', NULL),
(N'Core_01:8-1', 2, NULL, NULL, N'YES',       N'',   N'KF 判斷 special_395', N'special_395', N'Core_01:9-1'),
(N'Core_01:8-1', 3, NULL, NULL, N'NO',        N'M',  N'KF 判斷 special_395', N'special_395', NULL),
(N'Core_01:8-1', 4, NULL, NULL, N'其它',      N'P+', N'KF 判斷 special_395', N'special_395', NULL),
-- KF: independent special_54 tolerance checks
(N'Core_01:9-1', 1, NULL, NULL, N'>=10',    N'',   N'KF 判斷 Impedance tolerance', N'Impedance (ohm) tolerance', N'Core_01:10-1'),
(N'Core_01:9-1', 2, NULL, NULL, N'<10',     N'P+', N'KF 判斷 Impedance tolerance', N'Impedance (ohm) tolerance', NULL),
(N'Core_01:9-1', 3, NULL, NULL, N'非數字', N'P+', N'KF 判斷 Impedance tolerance', N'Impedance (ohm) tolerance', NULL),
-- KF: independent layer checks
(N'Core_01:10-1', 1, NULL, NULL, N'阻抗層空白', N'M',  N'KF 判斷各層材料', N'LAYER', NULL),
(N'Core_01:10-1', 2, NULL, NULL, N'含Core或P.P', N'P+', N'KF 判斷各層材料', N'LAYER', NULL),
(N'Core_01:10-1', 3, NULL, NULL, N'其它',       N'M',  N'KF 判斷各層材料', N'LAYER', NULL);

SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1
        FROM @Nodes AS n
        JOIN [TPLM].[dbo].[FlowNodeConfig] AS f
          ON f.node_id = n.node_id
    )
        THROW 50001, 'One or more proposed H3/KF node IDs are already in use. Review them before applying this script.', 1;

    IF NOT EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_01:1-1' AND branch_index = 1
          AND remark = N'S2/S2A/S3/YM/KF'
    )
        THROW 50002, 'Expected Core_01:1-1 branch 1 was not found. Review the site routing before applying this script.', 1;

    IF NOT EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_01:1-1' AND branch_index = 2 AND remark = N'H3'
    )
        THROW 50003, 'Expected Core_01:1-1 branch 2 for H3 was not found. Review the site routing before applying this script.', 1;

    IF EXISTS (
        SELECT 1 FROM [TPLM].[dbo].[FlowNodeConfig]
        WHERE node_id = N'Core_01:1-1' AND branch_index = 3
    )
        THROW 50004, 'Core_01:1-1 branch 3 already exists. Review it before applying this script.', 1;

    INSERT INTO [TPLM].[dbo].[FlowNodeConfig]
        (node_id, branch_index, threshold_value, [operator], remark, [True], memo, parameter_remark, next_node_id)
    SELECT node_id, branch_index, threshold_value, [operator], remark, true_value, memo, parameter_remark, next_node_id
    FROM @Nodes;

    UPDATE [TPLM].[dbo].[FlowNodeConfig]
       SET remark = N'S2/S2A/S3/YM'
     WHERE node_id = N'Core_01:1-1' AND branch_index = 1;

    UPDATE [TPLM].[dbo].[FlowNodeConfig]
       SET next_node_id = N'Core_01:5-1'
     WHERE node_id = N'Core_01:1-1' AND branch_index = 2;

    INSERT INTO [TPLM].[dbo].[FlowNodeConfig]
        (node_id, branch_index, threshold_value, [operator], remark, [True], memo, parameter_remark, next_node_id)
    VALUES
        (N'Core_01:1-1', 3, NULL, NULL, N'KF', N'', N'判斷廠區', N'', N'Core_01:8-1');

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
