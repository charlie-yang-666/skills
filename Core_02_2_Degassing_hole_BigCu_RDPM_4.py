import pyodbc
import re
import math


def block_04_rdpm_grade(session_data=None):
    _LAYER_A_STRUCTURE_SEQUENCE = (
        tuple(range(161, 179))
        + tuple(range(197, 204))
        + tuple(range(179, 197))
        + tuple(range(204, 211))
    )
    _LAYER_A_BY_STRUCTURE = {
        f'structure_{structure_number}': f'layerA{layer_index}'
        for layer_index, structure_number in enumerate(_LAYER_A_STRUCTURE_SEQUENCE, start=1)
    }


    def _build_layer_structure_fields(layer_count):
        """Return the ordered structure-field list for an even layer count from 2 to 50."""
        if layer_count < 2 or layer_count > 50 or layer_count % 2 != 0:
            raise ValueError('layer_count must be an even number from 2 to 50')

        fields = []
        for pair_index in range(min(layer_count, 36) // 2):
            fields.extend((
                f'structure_{161 + pair_index}',
                f'structure_{179 + pair_index}',
            ))
        for pair_index in range(max(0, layer_count - 36) // 2):
            fields.extend((
                f'structure_{197 + pair_index}',
                f'structure_{204 + pair_index}',
            ))

        if len(fields) != layer_count or len(set(fields)) != layer_count:
            raise AssertionError(f'Invalid structure mapping for {layer_count}L')
        return fields


    def _find_bigcu_material(customer_rm, known_materials):
        """Return the SQL-configured BigCu material contained in the customer value."""
        material_text = re.sub(r'[^A-Z0-9]+', '', str(customer_rm or '').upper())
        return next((m for m in sorted(known_materials, key=len, reverse=True) if m in material_text), None)


    def _lookup_bigcu_grade(material, area, rules_by_material):
        """Find the area-band grade loaded from FlowNodeConfig."""
        for low, up, grade in rules_by_material.get(material, ()):
            if (low is None or area >= low) and (up is None or area < up):
                return grade
        return None

    #02-2. Degassing hole - 大銅面 (Sirith) RDPM_4

    conn = pyodbc.connect(
        'DRIVER={ODBC Driver 17 for SQL Server};SERVER=10.44.28.42;DATABASE=TPLM;UID=sa;PWD=1qazXSW@'
    )
    cursor = conn.cursor()

    #定義變數
    session_data = session_data or {}
    name = session_data

    partnum_list = ['S2', 'S2A', 'S3', 'YM']

    # 查詢 layer，依 layer 數量選取 structure_161~structure_210
    cursor.execute("""
        SELECT itemwhat FROM [TPLM].[dbo].[control_page_history]
        WHERE web_parameter='layer' AND username = ?
    """, name)
    layer_row = cursor.fetchone()
    layer_value = str(layer_row.itemwhat).strip().upper() if layer_row and layer_row.itemwhat is not None else ''
    layer_match = re.fullmatch(r'(\d+)L', layer_value)
    if not layer_match:
        raise ValueError(f"RDPM_4: invalid or missing layer value: {layer_value!r}; expected values such as '16L'.")

    layer_count = int(layer_match.group(1))
    try:
        layer_structure_fields = _build_layer_structure_fields(layer_count)
    except ValueError as exc:
        raise ValueError(f"RDPM_4: unsupported layer value {layer_value!r}; expected an even value from 2L to 50L.") from exc

    print(f'[RDPM_4] layer={layer_value}; selected structures={layer_structure_fields!r}')

    # 查詢 partnum
    cursor.execute("""
        SELECT itemwhat FROM [TPLM].[dbo].[control_page_history]
        WHERE web_parameter='partnum' AND username = ?
    """, name)
    factory = cursor.fetchone().itemwhat
    print(f'[RDPM_4] factory={factory!r}')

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


    #print(f"partnum_value: {partnum_value}")
    RDPM_4=''
    RDPM4_temp=[]
    if factory in partnum_list:
        structure_layers = layer_structure_fields

        # ============================================================
        # 批次查詢：只查詢 layer 對照指定的 structure 欄位，
        # 取代原本固定讀取 50 個欄位。
        # ============================================================
        _stru_placeholders = ','.join('?' for _ in structure_layers)
        cursor.execute(f"""
            SELECT variablename, variablevalue FROM [TPLM].[dbo].[Structurestorevalue]
            WHERE variablename IN ({_stru_placeholders}) AND username = ?
        """, structure_layers + [name])
        _stru_map = {r.variablename: r.variablevalue for r in cursor.fetchall()}
        print(f'[RDPM_4][{factory}] structure fields: requested={len(structure_layers)}, found={len(_stru_map)}')

        values = []

        for layer in structure_layers:
            raw = _stru_map.get(layer)

            if raw is None:
                values.append('')
                continue

            s = str(raw).strip()

            # 視為空值
            if s.upper() in ('', 'N/A', 'N.A.', 'NA', 'NONE', 'NULL'):
                values.append('')
                continue

            # 處理 10x20 這種格式
            m = re.match(r'^\s*([\d.]+)\s*[xX]\s*([\d.]+)\s*$', s)
            if m:
                values.append(float(m.group(1)) * float(m.group(2)))
                continue

            try:
                values.append(float(s.replace(',', '')))
            except (ValueError, TypeError):
                values.append(s)   # 保留原始字串，後面判斷成 ?


        for layer, v in zip(structure_layers, values):
            if v == '':
                branch = 1
            elif isinstance(v, (int, float)):
                branch = 2 if v > 40 else 3
            else:
                branch = 4

            # Missing / N/A / blank BigCu area is explicitly graded M.
            result = 'M' if branch == 1 else _T('Core_02_2:2-1', branch)
            RDPM4_temp.append(result)
            print(
                f'[RDPM_4][{factory}] {layer}: raw={_stru_map.get(layer)!r}, '
                f'parsed={v!r} -> Core_02_2:2-1 branch {branch}, result={result!r}'
            )


        def get_best_value(values):
            priority = {'?':0,'R':1,'D':2,'P+':3,'P':4,'M':5}
            best = min(values, key=lambda x: priority.get(x, 5))
            return best

        RDPM_4 = get_best_value(RDPM4_temp) if RDPM4_temp else ''

        print(f'[RDPM_4][{factory}] priority-selected result={RDPM_4!r}; candidates={RDPM4_temp!r}')
    elif factory in ('H3', 'KF'):
        if factory == 'H3':
            blank_node_id = 'Core_02_2:3-1'
            membership_node_id = 'Core_02_2:4-1'
            material_node_id = 'Core_02_2:5-1'
            area_node_pattern = 'Core[_]02[_]2:6-%'
            expected_material_count = 9
        else:  # KF uses an independent FlowNodeConfig branch and threshold matrix.
            blank_node_id = 'Core_02_2:3-2'
            membership_node_id = 'Core_02_2:4-2'
            material_node_id = 'Core_02_2:5-2'
            area_node_pattern = 'Core[_]02[_]2:8-%'
            expected_material_count = 3
        stru_1 = [f'structure_{i}' for i in range(28, 10, -1)]
        stru_2 = [f'structure_{i}' for i in range(125, 118, -1)]
        stru_3 = [f'structure_{i}' for i in range(65, 83)]
        stru_4 = [f'structure_{i}' for i in range(140, 147)]
        top_layers = [f'structure_{i}' for i in range(203, 196, -1)] + [f'structure_{i}' for i in range(178, 160, -1)]
        bot_layers = [f'structure_{i}' for i in range(179, 197)] + [f'structure_{i}' for i in range(204, 211)]
        area_field_order = top_layers + bot_layers
        selected_positions = [area_field_order.index(field) for field in layer_structure_fields]
        hole_field_order = stru_2 + stru_1 + stru_3 + stru_4
        selected_hole_fields = [hole_field_order[i] for i in selected_positions]

        # ============================================================
        # 批次查詢：只讀取 layer 對照需要的大銅面欄位，以及相同位置的除氣孔欄位。
        # ============================================================
        layer_a_fields = [_LAYER_A_BY_STRUCTURE[field] for field in layer_structure_fields]
        _all_stru_fields = list(dict.fromkeys(selected_hole_fields + layer_structure_fields + layer_a_fields))
        _stru_placeholders = ','.join('?' for _ in _all_stru_fields)
        cursor.execute(f"""
            SELECT variablename, variablevalue FROM [TPLM].[dbo].[Structurestorevalue]
            WHERE variablename IN ({_stru_placeholders}) AND username = ?
        """, _all_stru_fields + [name])
        _stru_map = {r.variablename: r.variablevalue for r in cursor.fetchall()}

        def get_stru_values_list(layer_names):
            values = []
            for layer in layer_names:
                v = _stru_map.get(layer)
                values.append('' if v is None else v)
            return values

        all_values = get_stru_values_list(selected_hole_fields)
        print(f"[RDPM_4][{factory}] selected Degassing hole values: {all_values!r}")
        print(f'[RDPM_4][{factory}] degassing fields: selected={len(all_values)}, nonblank={sum(bool(str(v).strip()) for v in all_values)}')
        # 2. 大銅面面積(mm2) Area - Top/Bot Layer
        area_values = get_stru_values_list(layer_structure_fields)
        values = area_values  # 回傳只包含 layer 對照選中的面積欄位
        print(f'[RDPM_4][{factory}] area fields: selected={len(area_values)}, found={sum(bool(str(v).strip()) for v in area_values)}')
        # layerA1-layerA50 與 structure 欄位依提供的對照同存於 Structurestorevalue。
        layer_a_values = get_stru_values_list(layer_a_fields)
        print(f'[RDPM_4][{factory}] layerA fields: requested={len(layer_a_fields)}, found={sum(bool(str(v).strip()) for v in layer_a_values)}')

        # Product Structure 的材料字串仍由 psfifty/F-layer 欄位讀取，作為 ABF Type 比對來源。
        all_material_layers = [
            'psfifty_1','psfifty_25','psfifty_49','psfifty_73','psfifty_97','psfifty_121','psfifty_145','psfifty_169',
            'F16_17F_Dielectrical_material385_5563','F15_16F_Dielectrical_material387_5587','F14_15F_Dielectrical_material389_5619',
            'F13_14F_Dielectrical_material391_5643','F12_13F_Dielectrical_material393_5667','F11_12F_Dielectrical_material395_5691',
            'F10_11F_Dielectrical_material397_5715','F9_10F_Dielectrical_material399_5739','F8_9F_Dielectrical_material401_5763',
            'F7_8F_Dielectrical_material403_5787','F6_7F_Dielectrical_material405_5811','F5_6F_Dielectrical_material407_5835',
            'F4_5F_Dielectrical_material409_5859','F3_4F_Dielectrical_material411_5883','F2_3F_Dielectrical_material413_5907',
            'F1_2F_Dielectrical_material415_5931','Core_material_and_thickness417_5957','F1_2B_Dielectrical_material419_5983',
            'F2_3B_Dielectrical_material421_6729','F3_4B_Dielectrical_material423_6753','F4_5B_Dielectrical_material425_6777',
            'F5_6B_Dielectrical_material427_6801','F6_7B_Dielectrical_material429_6825','F7_8B_Dielectrical_material431_6849',
            'F8_9B_Dielectrical_material433_6873','F9_10B_Dielectrical_material435_6897','F10_11B_Dielectrical_material437_6921',
            'F11_12B_Dielectrical_material439_6945','F12_13B_Dielectrical_material441_6969','F13_14B_Dielectrical_material443_6993',
            'F14_15B_Dielectrical_material445_7017','F15_16B_Dielectrical_material447_7041','F16_17B_Dielectrical_material449_7065',
            'psfifty_205','psfifty_229','psfifty_253','psfifty_277','psfifty_301','psfifty_325','psfifty_349','psfifty_373'
        ]
        material_fields = [all_material_layers[position] for position in selected_positions[:-1]]
        _cell_placeholders = ','.join('?' for _ in material_fields)
        cursor.execute(f"""
            SELECT web_parameter, Value FROM [TPLM].[dbo].[t_tt_Cell_Data]
            WHERE web_parameter IN ({_cell_placeholders}) AND CellName = ?
        """, material_fields + [name])
        _cell_map = {row.web_parameter: row.Value for row in cursor.fetchall()}
        customer_RM = [_cell_map.get(field) or '' for field in material_fields]
        if not customer_RM:
            raise RuntimeError(f'No Product Structure material fields resolved for layer={layer_value}.')
        # The last area position shares the last available Product Structure material field.
        customer_RM_by_area = customer_RM + [customer_RM[-1]]
        product_material_fields_by_area = material_fields + [material_fields[-1]]
        print(f'[RDPM_4][{factory}] Product Structure material fields: requested={len(material_fields)}, found={len(_cell_map)}')

        # 依序處理：layerA 空白判斷、ABF 清單有/無、ABF Type，再進入面積節點。
        cursor.execute("""
            SELECT branch_index, remark AS material, next_node_id
            FROM [TPLM].[dbo].[FlowNodeConfig]
            WHERE node_id = ? AND branch_index BETWEEN 1 AND ?
            ORDER BY branch_index
        """, material_node_id, expected_material_count)
        material_rows = cursor.fetchall()
        material_nodes = {}
        for row in material_rows:
            material = str(row.material or '').strip().upper()
            next_node = str(row.next_node_id or '').strip()
            if not material or not next_node:
                raise ValueError(f"Invalid ABF type route at {material_node_id} branch {row.branch_index}.")
            material_nodes[material] = next_node

        if len(material_nodes) != expected_material_count:
            raise RuntimeError(f'Expected {expected_material_count} ABF types at {material_node_id}, found {len(material_nodes)}; apply the FlowNodeConfig SQL update first.')
        known_materials = set(material_nodes)
        cursor.execute("""
            SELECT node_id, branch_index, memo AS node_label, remark AS area_band,
                   [True] AS true_value, next_node_id
            FROM [TPLM].[dbo].[FlowNodeConfig]
            WHERE node_id LIKE ?
            ORDER BY node_id, branch_index
        """, area_node_pattern)
        area_rule_rows = cursor.fetchall()
        rules_by_material = {}
        na_branch_by_material = {}
        na_node_by_material = {}
        other_branch_by_material = {}
        material_by_node = {node_id: material for material, node_id in material_nodes.items()}
        for rule_row in area_rule_rows:
            node_id = str(rule_row.node_id or '').strip()
            material = material_by_node.get(node_id)
            area_band = str(rule_row.area_band or '').strip()
            if not material:
                raise ValueError(f"Unknown fourth-level FlowNodeConfig node {node_id!r}.")
            if area_band == 'N/A or N.A.':
                na_branch_by_material[material] = rule_row.branch_index
                na_node_by_material[material] = str(rule_row.next_node_id or '').strip()
                continue
            if area_band == '其他':
                other_branch_by_material[material] = rule_row.branch_index
                continue
            range_match = re.fullmatch(r'(\d+(?:\.\d+)?)\s*~\s*<\s*(\d+(?:\.\d+)?)', area_band)
            open_match = re.fullmatch(r'>=\s*(\d+(?:\.\d+)?)', area_band)
            if not (range_match or open_match):
                raise ValueError(f"Invalid FlowNodeConfig area remark at {node_id} branch {rule_row.branch_index}: {area_band!r}.")
            if range_match:
                low, up = map(float, range_match.groups())
            else:
                low, up = float(open_match.group(1)), None
            if low is not None and up is not None and low >= up:
                raise ValueError(f"Invalid FlowNodeConfig range at {node_id} branch {rule_row.branch_index}: low must be less than upper.")
            grade = '' if rule_row.true_value is None else str(rule_row.true_value).strip()
            if grade == '？':
                grade = '?'
            rules_by_material.setdefault(material, []).append((low, up, grade))

        missing_nodes = known_materials - set(rules_by_material)
        if missing_nodes:
            raise RuntimeError(f'Missing fourth-level area rules for ABF types: {sorted(missing_nodes)}.')
        missing_special = (
            (known_materials - set(na_branch_by_material))
            | {material for material, node in na_node_by_material.items() if not node}
            | (known_materials - set(other_branch_by_material))
        )
        if missing_special:
            raise RuntimeError(f'Missing N/A or other-area branches for ABF types: {sorted(missing_special)}.')
        for material, rules in rules_by_material.items():
            ordered_rules = sorted(rules, key=lambda rule: rule[0])
            if ordered_rules[0][0] != 0 or ordered_rules[-1][1] is not None or any(
                lower is None or previous_upper != lower
                for (_, previous_upper, _), (lower, _, _) in zip(ordered_rules, ordered_rules[1:])
            ):
                raise RuntimeError(f'Fourth-level area ranges for {material} must continuously cover 0 and above.')
        print(f'[RDPM_4][{factory}] hierarchical FlowNodeConfig: ABF types={len(material_nodes)}, area rows={len(area_rule_rows)}')

        def _is_na(value):
            return str(value or '').strip().upper() in ('N/A', 'N.A.')

        def _classify_area(value):
            text = '' if value is None else str(value).strip().replace(',', '')
            if text.upper() in ('N/A', 'N.A.'):
                return 'na', None
            dimensions = re.fullmatch(r'(\d+(?:\.\d+)?)\s*[xX]\s*(\d+(?:\.\d+)?)', text)
            if dimensions:
                area = float(dimensions.group(1)) * float(dimensions.group(2))
                return ('numeric', area) if math.isfinite(area) else ('other', None)
            try:
                area = float(text)
                return ('numeric', area) if math.isfinite(area) else ('other', None)
            except ValueError:
                return 'other', None

        def _abf_rank(layer_a_value, product_material_value, area_value, hole_value):
            layer_a_text = '' if layer_a_value is None else str(layer_a_value).strip()
            if not layer_a_text:
                return _T(blank_node_id, 1)

            material = _find_bigcu_material(product_material_value, known_materials)
            if material is None:
                return _T(membership_node_id, 2)

            area_kind, area = _classify_area(area_value)
            if area_kind == 'numeric':
                grade = _lookup_bigcu_grade(material, area, rules_by_material)
                if grade is None:
                    print(f'[RDPM_4][{factory}] no FlowNodeConfig area range: material={material!r}, area={area!r}')
                return grade
            if area_kind == 'na':
                branch = 1 if _is_na(hole_value) else 2
                return _T(na_node_by_material[material], branch)
            return _T(material_nodes[material], other_branch_by_material[material])

        for i in range(len(layer_a_values)):
            rank = _abf_rank(layer_a_values[i], customer_RM_by_area[i], area_values[i], all_values[i])

            if rank is not None:
                RDPM4_temp.append(rank)
            print(
                f'[RDPM_4][{factory}] layerA={layer_a_fields[i]}:{layer_a_values[i]!r}, '
                f'ProductStructure={product_material_fields_by_area[i]}:{customer_RM_by_area[i]!r}, '
                f'hole={selected_hole_fields[i]}:{all_values[i]!r}, '
                f'area={layer_structure_fields[i]}:{area_values[i]!r}, rank={rank!r}'
            )

        print(f'[RDPM_4][{factory}] all selected layers evaluated; candidates={RDPM4_temp!r}')

        def get_best_value(values):
            priority = {'?':0,'R':1,'D':2,'P+':3,'P':4,'M':5}
            best = min(values, key=lambda x: priority.get(x, 5))
            return best

        RDPM_4 = get_best_value(RDPM4_temp) if RDPM4_temp else ''
    print(f'[RDPM_4] final result={RDPM_4!r}')
    cursor.close()
    conn.close()

    return {
        'RDPM_4': RDPM_4,
        '_params': {
            'Area':  values
        },
        '_db': [('RDPM_4', RDPM_4)],
    }

if __name__ == "__main__":
    block_04_rdpm_grade('u00442_2247k16b01-0912-r1.s2.2')