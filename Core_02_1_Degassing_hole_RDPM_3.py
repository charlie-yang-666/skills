import pyodbc
import re
import math

def block_03_rdpm_grade(session_data=None):
    # 02-1. Degassing hole (Sirith) RDPM_3

    conn = pyodbc.connect(
        'DRIVER={ODBC Driver 17 for SQL Server};SERVER=10.44.28.42;DATABASE=TPLM;UID=sa;PWD=1qazXSW@'
    )
    cursor = conn.cursor()

    # 定義變數
    session_data = session_data or {}
    name = session_data

    RDPM_3 = ''
    degassing_area = ''   # 先給預設值，避免 return 時 NameError

    # 查詢 partnum
    cursor.execute("""
        SELECT itemwhat FROM [TPLM].[dbo].[control_page_history]
        WHERE web_parameter='partnum' AND username = ?
    """, name)
    row = cursor.fetchone()
    factory = row.itemwhat if row else ''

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


    # 統一處理「空值」：None / 'None' / 'NULL' / 空白 → 空字串（其餘原樣回傳）
    def _to_empty(v):
        if v is None:
            return ''
        s = str(v).strip()
        if s.upper() in ('', 'NONE', 'NULL'):
            return ''
        return s

    # 安全轉面積：WxH → 相乘；純數字 → 圓面積；其餘 → 0（代表沒值）
    def _to_area(v):
        s = _to_empty(v)
        if s == '':
            return 0
        m = re.match(r'^\s*([\d.]+)\s*[xX]\s*([\d.]+)\s*$', s)
        if m:
            return float(m.group(1)) * float(m.group(2))
        try:
            return math.pi * (float(s) / 2) ** 2
        except (ValueError, TypeError):
            return 0

    if factory != 'H3':
        stru_1 = [f'structure_{i}' for i in range(28, 10, -1)]
        stru_2 = [f'structure_{i}' for i in range(125, 118, -1)]
        stru_3 = [f'structure_{i}' for i in range(65, 83)]
        stru_4 = [f'structure_{i}' for i in range(140, 147)]

        # YM and S3 also need layerA1~layerA50 for their factory-specific checks.
        _all_stru_fields = stru_2 + stru_1 + stru_3 + stru_4
        if factory in ('YM', 'S3'):
            _all_stru_fields += [f'layerA{i}' for i in range(1, 51)]
        _placeholders = ','.join('?' for _ in _all_stru_fields)
        cursor.execute(f"""
            SELECT variablename, variablevalue FROM [TPLM].[dbo].[Structurestorevalue]
            WHERE variablename IN ({_placeholders}) AND username = ?
        """, _all_stru_fields + [name])
        _stru_map = {r.variablename: r.variablevalue for r in cursor.fetchall()}

        def get_stru_values_list(layer_names):
            return [_to_empty(_stru_map.get(layer)) for layer in layer_names]

        all_values = (
            get_stru_values_list(stru_2) +
            get_stru_values_list(stru_1) +
            get_stru_values_list(stru_3) +
            get_stru_values_list(stru_4)
        )
        degassingrank = []
        if factory == 'YM':
            # 依 RFQ ID 對照表排列：layerA24~1，再來 layerA26~49。
            # layerA25、layerA50 沒有材料 ID，依確認規則判為 ?。
            ym_material_layers = [
                'psfifty_7',
                'psfifty_31',
                'psfifty_55',
                'psfifty_79',
                'psfifty_103',
                'psfifty_127',
                'psfifty_151',
                'psfifty_175',
                'F16_17F_Dielectrical_material385_5569',
                'F15_16F_Dielectrical_material387_5593',
                'F14_15F_Dielectrical_material389_5625',
                'F13_14F_Dielectrical_material391_5649',
                'F12_13F_Dielectrical_material393_5673',
                'F11_12F_Dielectrical_material395_5697',
                'F10_11F_Dielectrical_material397_5721',
                'F9_10F_Dielectrical_material399_5745',
                'F8_9F_Dielectrical_material401_5769',
                'F7_8F_Dielectrical_material403_5793',
                'F6_7F_Dielectrical_material405_5817',
                'F5_6F_Dielectrical_material407_5841',
                'F4_5F_Dielectrical_material409_5865',
                'F3_4F_Dielectrical_material411_5889',
                'F2_3F_Dielectrical_material413_5913',
                'F1_2F_Dielectrical_material415_5938',
                'F1_2B_Dielectrical_material419_5990',
                'F2_3B_Dielectrical_material421_6735',
                'F3_4B_Dielectrical_material423_6759',
                'F4_5B_Dielectrical_material425_6783',
                'F5_6B_Dielectrical_material427_6807',
                'F6_7B_Dielectrical_material429_6831',
                'F7_8B_Dielectrical_material431_6855',
                'F8_9B_Dielectrical_material433_6879',
                'F9_10B_Dielectrical_material435_6903',
                'F10_11B_Dielectrical_material437_6927',
                'F11_12B_Dielectrical_material439_6951',
                'F12_13B_Dielectrical_material441_6975',
                'F13_14B_Dielectrical_material443_6999',
                'F14_15B_Dielectrical_material445_7023',
                'F15_16B_Dielectrical_material447_7047',
                'F16_17B_Dielectrical_material449_7071',
                'psfifty_211',
                'psfifty_235',
                'psfifty_259',
                'psfifty_283',
                'psfifty_307',
                'psfifty_331',
                'psfifty_355',
                'psfifty_379',
            ]
            ym_material_layer_names = (
                [f'layerA{i}' for i in range(24, 0, -1)] +
                [f'layerA{i}' for i in range(26, 50)]
            )
            ym_material_by_layer = dict(zip(ym_material_layer_names, ym_material_layers))

            # all_values 沿用原 structure 順序：125~119、28~11、65~82、140~146。
            # 依提供的對照：layerA1~18 → 11~28，layerA19~25 → 119~125，
            # layerA26~43 → 65~82，layerA44~50 → 140~146。
            ym_layer_names = (
                [f'layerA{i}' for i in range(25, 0, -1)] +
                [f'layerA{i}' for i in range(26, 51)]
            )

            _cell_placeholders = ','.join('?' for _ in ym_material_layers)
            cursor.execute(f"""
                SELECT web_parameter, Value FROM [TPLM].[dbo].[t_tt_Cell_Data]
                WHERE web_parameter IN ({_cell_placeholders}) AND CellName = ?
            """, ym_material_layers + [name])
            _cell_map = {r.web_parameter: r.Value for r in cursor.fetchall()}

            ym_priority = {
                'R': 0,
                'D': 1,
                'P+': 2,
                'P': 3,
                'M': 4,
                '?': 5,
                '': 6,
            }

            area_60 = math.pi * (60 / 2) ** 2
            area_100 = math.pi * (100 / 2) ** 2
            area_200 = math.pi * (200 / 2) ** 2

            ym_structure_names = stru_2 + stru_1 + stru_3 + stru_4
            for layer_name, structure_name, value in zip(ym_layer_names, ym_structure_names, all_values):
                # 沿用非 H3 的回傳型態：degassing_area 是依原順序最後算到的面積。
                # 此值不一定是產生最終等級的那一層。
                area = None
                width = height = None
                is_rectangle = 'x' in value.lower()
                if value:
                    if is_rectangle:
                        m = re.match(r'^\s*([\d.]+)\s*[xX]\s*([\d.]+)\s*$', value)
                        if m:
                            try:
                                width, height = float(m.group(1)), float(m.group(2))
                                candidate_area = width * height
                                if (math.isfinite(width) and math.isfinite(height)
                                        and math.isfinite(candidate_area)):
                                    area = candidate_area
                            except (ValueError, OverflowError):
                                pass
                        if area is None:
                            degassing_area = 0
                    elif value.upper() not in ('N/A', 'N.A.', 'NA'):
                        try:
                            diameter = float(value)
                            if diameter >= 0 and math.isfinite(diameter):
                                candidate_area = math.pi * (diameter / 2) ** 2
                                if math.isfinite(candidate_area):
                                    area = candidate_area
                        except (ValueError, TypeError, OverflowError):
                            pass
                    if area is not None:
                        degassing_area = area

                material_id = ym_material_by_layer.get(layer_name)
                material = _to_empty(_cell_map.get(material_id)) if material_id else ''

                print(f'\n層別：{layer_name} | layerA 原始值：{_stru_map.get(layer_name)!r}')
                print(f'  除氣孔：{structure_name} | 原始值：{_stru_map.get(structure_name)!r} | 面積：{area} um^2')
                print(f'  材料 ID：{material_id} | 材料原始值：{_cell_map.get(material_id)!r}')

                if not material:
                    # 沒有材料 ID、材料值空白或查不到：此層為 ?。
                    degassingrank.append(_T('Core_02_1:2-1', 2))
                    print('  該層評等：?（材料 ID 或材料值缺失）')
                    continue
                if not _to_empty(_stru_map.get(layer_name)):
                    # 已取得材料且 layerA 空白：依表格判 M。
                    degassingrank.append(_T('Core_02_1:2-1', 3))
                    print('  該層評等：M（layerA 空白）')
                    continue
                if area is None:
                    # layerA 有文字，但孔徑不是數字或數字x數字。
                    degassingrank.append(_T('Core_02_1:2-1', 4))
                    print('  該層評等：P+（除氣孔不是有效數字或數字x數字）')
                    continue

                # ============================================================
                # 2026-11-06 修改：矩形孔移除「面積級距」評等，只保留尺寸評等。
                #   - 矩形：一邊 400、另一邊 35~50（可互換）→ P，其餘 → P+
                #   - 圓孔：維持原本面積級距
                #     GL102／GL107：<60 P+、60~100 P、100~200 M、>200 P+
                #     其他材料：<100 P+、100~200 M、>200 P+
                # ============================================================
                if any(code in material.upper() for code in ('GL102', 'GL107')):
                    if is_rectangle:
                        # 矩形：只留尺寸評等（面積級距已停用）
                        special_size = (
                            (width == 400 and 35 <= height <= 50) or
                            (height == 400 and 35 <= width <= 50)
                        )
                        size_rank = _T('Core_02_1:3-1', 1) if special_size else _T('Core_02_1:3-1', 2)
                        degassingrank.append(size_rank)
                        print(f'  GL102／GL107 矩形孔：尺寸評等={size_rank}（面積級距已停用）')
                    else:
                        # 圓孔：維持原本面積級距
                        if area < area_60 or area > area_200:
                            area_rank = _T('Core_02_1:3-1', 3)
                        elif area < area_100:
                            area_rank = _T('Core_02_1:3-1', 4)
                        else:
                            area_rank = _T('Core_02_1:3-1', 5)
                        degassingrank.append(area_rank)
                        print(f'  GL102／GL107 圓孔：面積評等={area_rank}')

                elif is_rectangle:
                    # 其他材料矩形孔：只留尺寸評等（面積級距已停用）
                    special_size = (
                        (width == 400 and 35 <= height <= 50) or
                        (height == 400 and 35 <= width <= 50)
                    )
                    size_rank = _T('Core_02_1:3-2', 1) if special_size else _T('Core_02_1:3-2', 2)
                    degassingrank.append(size_rank)
                    print(f'  其他材料矩形孔：尺寸評等={size_rank}（面積級距已停用）')

                else:
                    # 其他材料圓孔：維持原本面積級距
                    degassingrank.append(_T('Core_02_1:3-2', 3) if area_100 <= area <= area_200 else _T('Core_02_1:3-2', 4))
                    print('  材料分類：其他材料，依圓孔面積判斷')

                print(f'  該層評等：{degassingrank[-1]}')

        elif factory == 'S3':
            # S3: judge Degassing hole data from layerA1~50 and each matching structure field.
            layer_names = [f'layerA{i}' for i in range(1, 51)]
            structure_names = (
                [f'structure_{i + 10}' for i in range(1, 19)] +
                [f'structure_{i + 100}' for i in range(19, 26)] +
                [f'structure_{i + 39}' for i in range(26, 44)] +
                [f'structure_{i + 96}' for i in range(44, 51)]
            )
            layer_to_structure = dict(zip(layer_names, structure_names))
            min_area = math.pi * (100 / 2) ** 2
            max_area = math.pi * (200 / 2) ** 2
            degassingrank = []
            numeric_pattern = r'^[+-]?(?:\d+(?:\.\d*)?|\.\d+)$'
            rectangle_pattern = (
                r'^\s*([+-]?(?:\d+(?:\.\d*)?|\.\d+))\s*[xX]\s*'
                r'([+-]?(?:\d+(?:\.\d*)?|\.\d+))\s*$'
            )

            for layer_name in layer_names:
                layer_value = _to_empty(_stru_map.get(layer_name))
                structure_value = _to_empty(_stru_map.get(layer_to_structure[layer_name]))

                if not layer_value:
                    # Branch 7: layerA is blank -> M.
                    degassingrank.append(_T('Core_02_1:2-3', 7))
                    continue
                if not structure_value:
                    # Missing Degassing hole data is treated as other format -> branch 3 (P+).
                    degassingrank.append(_T('Core_02_1:2-3', 3))
                    continue
                if structure_value.upper() in ('N/A', 'N.A.', 'NA'):
                    degassingrank.append(_T('Core_02_1:2-3', 2))
                    continue

                area = None
                rectangle_match = re.match(rectangle_pattern, structure_value)
                if rectangle_match:
                    try:
                        width = float(rectangle_match.group(1))
                        height = float(rectangle_match.group(2))
                        candidate_area = width * height
                        if (width >= 0 and height >= 0 and math.isfinite(width)
                                and math.isfinite(height) and math.isfinite(candidate_area)):
                            area = candidate_area
                    except (ValueError, OverflowError):
                        pass
                elif re.match(numeric_pattern, structure_value):
                    try:
                        diameter = float(structure_value)
                        candidate_area = math.pi * (diameter / 2) ** 2
                        if math.isfinite(diameter) and math.isfinite(candidate_area):
                            area = candidate_area
                    except (ValueError, OverflowError):
                        pass

                if area is None:
                    degassingrank.append(_T('Core_02_1:2-3', 3))
                elif area > max_area:
                    degassingrank.append(_T('Core_02_1:2-3', 6))
                elif area >= min_area:
                    degassingrank.append(_T('Core_02_1:2-3', 4))
                else:
                    degassingrank.append(_T('Core_02_1:2-3', 5))

                degassing_area = area if area is not None else 0

        else:
            # 濾掉空值（含 'None' / 空白）
            all_values = [v for v in all_values if v != '']

            _dnode = 'Core_02_1:2-2' if factory in ['S2', 'S2A', 'YM', 'KF'] else 'Core_02_1:2-3'
            for value in all_values:
                if 'x' in value.lower():
                    m = re.match(r'^\s*([\d.]+)\s*[xX]\s*([\d.]+)\s*$', value)
                    if m:
                        degassing_area = float(m.group(1)) * float(m.group(2))
                    else:
                        degassing_area = 0
                elif value.upper() in ('N/A', 'N.A.', 'NA'):
                    degassingrank.append(_T(_dnode, 2))
                    continue
                else:
                    try:
                        degassing_area = math.pi * (float(value) / 2) ** 2
                    except (ValueError, TypeError):
                        degassingrank.append(_T(_dnode, 3))
                        continue

                min_area = math.pi * (100 / 2) ** 2
                max_area = math.pi * (200 / 2) ** 2
                if factory in ['S2', 'S2A', 'YM', 'KF']:
                    if degassing_area < min_area:
                        degassingrank.append(_T('Core_02_1:2-2', 4))
                    elif degassing_area > max_area:
                        degassingrank.append(_T('Core_02_1:2-2', 5))
                    else:
                        degassingrank.append(_T('Core_02_1:2-2', 6))
                else:
                    if degassing_area >= min_area:
                        degassingrank.append(_T('Core_02_1:2-3', 4))
                    else:
                        degassingrank.append(_T('Core_02_1:2-3', 5))

        def get_best_value(values):
            priority = {'R': 0, 'D': 1, 'P+': 2, 'P': 3, 'M': 4, '': 5}
            if factory == 'YM':
                priority = ym_priority
            return min(values, key=lambda x: priority.get(x, 5))

        if degassingrank:
            RDPM_3 = get_best_value(degassingrank)
        else:
            # No degassing-hole values use each factory's existing invalid/other-format branch;
            # there is no separate no-data branch.
            fallback = {
                'YM': ('Core_02_1:2-1', 4),       # non-numeric / unparseable format -> P+
                'S2': ('Core_02_1:2-2', 3),       # non-numeric -> configured blank result
                'S2A': ('Core_02_1:2-2', 3),
                'KF': ('Core_02_1:2-2', 3),
            }
            fallback_node, fallback_branch = fallback.get(factory, ('Core_02_1:2-3', 3))
            RDPM_3 = _T(fallback_node, fallback_branch)
            degassing_area = ''

    else:
        # H3 廠：依 02-1.csv，以 layerA1~50 對應的 structure 值判斷。
        layer_names = [f'layerA{i}' for i in range(1, 51)]
        structure_names = (
            [f'structure_{i + 10}' for i in range(1, 19)] +
            [f'structure_{i + 100}' for i in range(19, 26)] +
            [f'structure_{i + 39}' for i in range(26, 44)] +
            [f'structure_{i + 96}' for i in range(44, 51)]
        )
        layer_to_structure = dict(zip(layer_names, structure_names))
        structure_names = [layer_to_structure[layer] for layer in layer_names]
        _h3_fields = list(dict.fromkeys(layer_names + structure_names))
        _h3_placeholders = ','.join('?' for _ in _h3_fields)
        cursor.execute(f"""
            SELECT variablename, variablevalue FROM [TPLM].[dbo].[Structurestorevalue]
            WHERE variablename IN ({_h3_placeholders}) AND username = ?
        """, _h3_fields + [name])
        _h3_map = {row.variablename: row.variablevalue for row in cursor.fetchall()}

        area_100 = math.pi * (100 / 2) ** 2
        degassing_area = []
        h3_ranks = []
        numeric_pattern = r'^[+-]?(?:\d+(?:\.\d*)?|\.\d+)$'
        rectangle_pattern = (
            r'^\s*([+-]?(?:\d+(?:\.\d*)?|\.\d+))\s*[xX]\s*'
            r'([+-]?(?:\d+(?:\.\d*)?|\.\d+))\s*$'
        )

        def _structure_area(raw_value):
            """Return (area, kind): kind is numeric, missing, or other."""
            value = _to_empty(raw_value)
            if value.upper() in ('', 'N/A', 'N.A.', 'NA'):
                return None, 'missing'

            rectangle_match = re.match(rectangle_pattern, value)
            if rectangle_match:
                try:
                    width = float(rectangle_match.group(1))
                    height = float(rectangle_match.group(2))
                    area = width * height
                except (ValueError, OverflowError):
                    return None, 'other'
                if math.isfinite(width) and math.isfinite(height) and math.isfinite(area):
                    return area, 'numeric'
                return None, 'other'

            if re.match(numeric_pattern, value):
                try:
                    diameter = float(value)
                    area = math.pi * (diameter / 2) ** 2
                except (ValueError, OverflowError):
                    return None, 'other'
                if math.isfinite(diameter) and math.isfinite(area):
                    return area, 'numeric'
            return None, 'other'

        for layer_name, structure_name in zip(layer_names, structure_names):
            layer_value = _to_empty(_h3_map.get(layer_name))
            structure_value = _h3_map.get(structure_name)
            area, value_kind = _structure_area(structure_value)
            degassing_area.append(area if area is not None else 0)

            if not layer_value:
                # layerA 空白 → M
                h3_ranks.append(_T('Core_02_1:2-4', 5))
            elif value_kind == 'missing':
                # structure 為 N/A、NA 或空白 → D
                h3_ranks.append(_T('Core_02_1:2-4', 4))
            elif value_kind == 'other':
                # 不是數字或「數字 x 數字」→ P+
                h3_ranks.append(_T('Core_02_1:2-4', 3))
            elif area < area_100:
                # 圓孔面積或矩形寬 x 高小於 100 um 圓面積 → P+
                h3_ranks.append(_T('Core_02_1:2-4', 2))
            else:
                # 圓孔面積或矩形寬 x 高大於等於 100 um 圓面積 → M
                h3_ranks.append(_T('Core_02_1:2-4', 1))

        h3_priority = {'R': 0, 'D': 1, 'P+': 2, 'P': 3, 'M': 4, '?': 5, '': 6}
        RDPM_3 = min(h3_ranks, key=lambda value: h3_priority.get(value, 6)) if h3_ranks else ''

    cursor.close()
    conn.close()
    print(factory)
    print(f"RDPM_3: {RDPM_3}")

    return {
        'RDPM_3': RDPM_3,
        '_params': {
            'Degassing hole design Size': degassing_area,
        },
        '_db': [('RDPM_3', RDPM_3)],
    }

if __name__ == "__main__":
    block_03_rdpm_grade('u00442_2247k16b01-0912-r1.s2.2')
