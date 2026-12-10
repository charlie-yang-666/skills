def block_01_rdpm_grade(session_data=None):
    # 01. Impedance (Sirith) RPDM_1

    try:
        import pyodbc
    except ImportError as exc:
        raise RuntimeError('Install pyodbc before running this block') from exc

    conn = pyodbc.connect(
        'DRIVER={ODBC Driver 17 for SQL Server};SERVER=10.44.28.42;DATABASE=TPLM;UID=sa;PWD=1qazXSW@'
    )
    cursor = conn.cursor()

    session_data = session_data or {}
    # 定義變數
    name = session_data

    # 回傳用變數：先給預設值，避免 H3 廠走不到定義而 NameError
    special_54_value = 0
    special_35_value = ''
    special_395_raw = None
    special_395_value = ''
    RDPM_1 = ''

    # KF now follows the H3 decision tree from 01.csv.
    partnum_list = ['S2', 'S2A', 'S3', 'YM']
    h3_kf_partnums = {'H3', 'KF'}

    # 查詢 partnum
    cursor.execute("""
        SELECT itemwhat FROM [TPLM].[dbo].[control_page_history]
        WHERE web_parameter='partnum' AND username = ?
    """, name)
    row = cursor.fetchone()
    partnum_value = row.itemwhat if row else ''

    # 統一處理「空值」：None / 'None' / 'NULL' / 'N/A' / 空白 → 都當空字串
    def _to_empty(v):
        if v is None:
            return ''
        s = str(v).strip()
        if s.upper() in ('', 'NONE', 'NULL', 'N/A', 'N.A.', 'NA'):
            return ''
        return s

    # ---------- 結果字串改抓 FlowNodeConfig 的 TRUE 欄；判斷條件維持寫死 ----------
    # [True] 是 SQL 保留字要加中括號；用 AS 取別名，避開 Python 關鍵字的問題
    cursor.execute("""
        SELECT node_id, branch_index, [True] AS true_value
        FROM [TPLM].[dbo].[FlowNodeConfig]
    """)
    true_map = {}
    for row in cursor.fetchall():
        true_map[(row.node_id, row.branch_index)] = row.true_value

    def _T(node_id, branch_index):
        """取 FlowNodeConfig 指定節點/分支的 TRUE 值。
        TRUE 是空白（空值/None，或在儲存格裡打了「空白」「空值」文字）→ 一律轉為空值 ''；
        只有 (node_id, branch_index) 在表裡完全不存在時才回 '?'（屬設定錯誤）。"""
        key = (node_id, branch_index)
        if key not in true_map:
            return '?'
        v = true_map[key]
        v = '' if v is None else str(v).strip()
        if v in ('', '空白', '空值'):
            return ''
        # 全形問號統一輸出半形
        return '?' if v == '？' else v

    if partnum_value in partnum_list or partnum_value in h3_kf_partnums:
        # imp_layers 範圍
        imp_layers_1 = [f'special_{i}' for i in range(36, 54)]
        imp_layers_2 = [f'special_{i}' for i in range(55, 73)]
        imp_layers_3 = [f'special_{i}' for i in range(73, 80)]
        imp_layers_4 = [f'special_{i}' for i in range(80, 87)]
        # spe_layers 範圍
        spe_layers = [f'layerA{i}' for i in range(1, 26)]

        # ============================================================
        # 批次查詢：special_54、special_35、imp_layers_1~4（50個）、
        # spe_layers（25個）全部一次查完 Special_Processstorevalue
        # ============================================================
        _sp_fields = ['special_54', 'special_35', 'special_395'] + imp_layers_1 + imp_layers_2 + imp_layers_3 + imp_layers_4 + spe_layers
        _sp_placeholders = ','.join('?' for _ in _sp_fields)
        cursor.execute(f"""
            SELECT variablename, variablevalue FROM [TPLM].[dbo].[Special_Processstorevalue]
            WHERE variablename IN ({_sp_placeholders}) AND username = ?
        """, _sp_fields + [name])
        _sp_map = {r.variablename: r.variablevalue for r in cursor.fetchall()}

        # special_54：轉數字，非數字一律當 0（防 float('None') / float('N/A') 崩潰）
        _raw54 = _sp_map.get('special_54')
        try:
            special_54_value = float(_raw54) if _raw54 not in (None, '') else 0
        except (TypeError, ValueError):
            special_54_value = 0

        special_35_value = _to_empty(_sp_map.get('special_35'))
        special_395_raw = _sp_map.get('special_395')
        special_395_value = _to_empty(special_395_raw)

        def get_imp_values(layer_names):
            values = []
            for layer in layer_names:
                values.append(_to_empty(_sp_map.get(layer)))
            return values

        up_value = get_imp_values(imp_layers_1 + imp_layers_3)

        def get_layer_values(layer_names):
            values = []
            for layer in layer_names:
                values.append(_to_empty(_sp_map.get(layer)))
            return values

        layer_what = get_layer_values(spe_layers)
        layer_what = [item for item in layer_what if item != '']

        # ⚠️ 注意：core_list[0] 是 'corename'，會對應到 layer_what[0]（layerA 第一層）。
        # 若 layerA1 不是中心核心層，此對應需依實際疊構順序調整。
        core_list = ['corename'] + [f'Top_of_Core_Name{i+1}' for i in range(len(layer_what) - 1)]

        # 取 up_value 中對應 layer_what 數量的前 N 個值，
        # 用來判斷該位置是否要直接給 'M'
        imp_check_values = up_value[:len(layer_what)]

        def evaluate_layer_grade(layer_node_id='Core_01:4-1'):
            # The legacy path uses Core_01:4-1. H3 and KF pass independent
            # node IDs so users can customize each site's results separately.
            _core_fields = core_list[:len(layer_what)]
            _core_map = {}
            if _core_fields:
                _core_placeholders = ','.join('?' for _ in _core_fields)
                cursor.execute(f"""
                    SELECT web_parameter, Value FROM [TPLM].[dbo].[t_tt_Cell_Data]
                    WHERE web_parameter IN ({_core_placeholders}) AND CellName = ?
                """, _core_fields + [name])
                _core_map = {r.web_parameter: r.Value for r in cursor.fetchall()}

            if not layer_what:
                return _T(layer_node_id, 1)

            grades = []
            for i in range(len(layer_what)):
                # Empty impedance layer maps to this site's branch 1 (M).
                if imp_check_values[i] in ['', None]:
                    grades.append(_T(layer_node_id, 1))
                    continue
                core_value = _core_map.get(core_list[i]) or ''
                core_value = str(core_value)
                if ('Core' in core_value) or ('P.P' in core_value):
                    grades.append(_T(layer_node_id, 2))
                else:
                    grades.append(_T(layer_node_id, 3))

            # Keep the existing best-grade precedence for multiple layers.
            priority = {'R': 0, 'D': 1, 'P+': 2, 'P': 3, 'M': 4, '': 5}
            return min(grades, key=lambda grade: priority.get(grade, 5)) if grades else ''

        if partnum_value in h3_kf_partnums:
            # H3 and KF intentionally use separate FlowNodeConfig nodes so
            # users can customize each site's output independently.
            site_nodes = {
                'H3': ('Core_01:5-1', 'Core_01:6-1', 'Core_01:7-1'),
                'KF': ('Core_01:8-1', 'Core_01:9-1', 'Core_01:10-1'),
            }
            monitor_node, tolerance_node, layer_node = site_nodes[partnum_value]

            # CSV decision tree: non-text, YES, NO, and other text each use
            # their own configurable result branch.
            if not isinstance(special_395_raw, str):
                RDPM_1 = _T(monitor_node, 1)
            elif special_395_value.upper() == 'NO':
                RDPM_1 = _T(monitor_node, 3)
            elif special_395_value.upper() != 'YES':
                RDPM_1 = _T(monitor_node, 4)
            else:
                raw_tolerance = _sp_map.get('special_54')
                try:
                    tolerance = float(str(raw_tolerance).strip()) if raw_tolerance is not None and str(raw_tolerance).strip() else None
                except (TypeError, ValueError):
                    tolerance = None
                if tolerance is None:
                    RDPM_1 = _T(tolerance_node, 3)
                elif tolerance < 10:
                    RDPM_1 = _T(tolerance_node, 2)
                else:
                    RDPM_1 = evaluate_layer_grade(layer_node)
        elif special_35_value == 'YES':
            if special_54_value >= 10:
                RDPM_1 = evaluate_layer_grade()
            else:
                RDPM_1 = _T('Core_01:3-1', 2)
        elif special_35_value == 'NO':
            RDPM_1 = _T('Core_01:2-1', 2)
        else:
            RDPM_1 = _T('Core_01:2-1', 3)
    else:
        # Sites outside the configured legacy and H3/KF branches keep the
        # terminal result from Core_01:1-1 branch 2.
        RDPM_1 = _T('Core_01:1-1', 2)

    print(f"RDPM_1: {RDPM_1}")

    return {
        'RDPM_1': RDPM_1,
        '_params': {
            'Impedance Monitor Layer 公差值': special_54_value,
            'Impedance Monitor Layer YES/NO': special_35_value,
            'H3/KF special_395': special_395_value if partnum_value in h3_kf_partnums else '',
        },
        '_db': [('RDPM_1', RDPM_1)],
    }

if __name__ == "__main__":
    block_01_rdpm_grade('05165_RDPM TEST 0720 impedance')
