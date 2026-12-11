# RDPM_4 `layer` → `structure` 對照表（依補充範例更新）

依目前提供的例子，假設 `layer` 都是偶數 L（2L、4L、…、50L），並按序累加欄位：

- 先逐對加入 `(structure_161, structure_179)`、`(structure_162, structure_180)`，依此類推，到 `(structure_178, structure_196)`。
- 超過 36L 後，改為逐對加入 `(structure_197, structure_204)`、`(structure_198, structure_205)`，依此類推，到 `(structure_203, structure_210)`。
- 每一列都是「累積對照」；例如 4L 已包含 2L 的兩個欄位，再加 162、180。

| layer (`itemwhat`) | 累積對照的簡寫 |
|---|---|
| 2L | 161, 179 |
| 4L | 2L + 162, 180 |
| 6L | 4L + 163, 181 |
| 8L | 6L + 164, 182 |
| 10L | 8L + 165, 183 |
| 12L | 10L + 166, 184 |
| 14L | 12L + 167, 185 |
| 16L | 14L + 168, 186 |
| 18L | 16L + 169, 187 |
| 20L | 18L + 170, 188 |
| 22L | 20L + 171, 189 |
| 24L | 22L + 172, 190 |
| 26L | 24L + 173, 191 |
| 28L | 26L + 174, 192 |
| 30L | 28L + 175, 193 |
| 32L | 30L + 176, 194 |
| 34L | 32L + 177, 195 |
| 36L | 34L + 178, 196 |
| 38L | 完整 36L 對照 + 197, 204 |
| 40L | 38L 對照 + 198, 205 |
| 42L | 40L 對照 + 199, 206 |
| 44L | 42L 對照 + 200, 207 |
| 46L | 44L 對照 + 201, 208 |
| 48L | 46L 對照 + 202, 209 |
| 50L | 48L 對照 + 203, 210 |

`structure_161` 等數字代表完整欄位名稱，例如 `161` = `structure_161`。按此規則，50L 的對照順序是 `(161,179)` 至 `(178,196)`，再接 `(197,204)` 至 `(203,210)`；欄位集合涵蓋 `structure_161` 至 `structure_210`。

此版本已依你補充的 38L、40L、42L 範例修正；layer 數量仍假設是偶數 L（2L、4L……50L）。

## `layerA1`–`layerA50` → `Structurestorevalue` 欄位對照

H3 的材料值也存於 `[Structurestorevalue]`，依提供的四張對照圖配對：

- `layerA1`–`layerA18` → `structure_161`–`structure_178`
- `layerA19`–`layerA25` → `structure_197`–`structure_203`
- `layerA26`–`layerA43` → `structure_179`–`structure_196`
- `layerA44`–`layerA50` → `structure_204`–`structure_210`

RDPM_4 H3 依 layer 數選出大銅面 `structure_*` 欄位，再用此對照查取同位置的 `layerA*` 材料值；兩者都從 `[Structurestorevalue]` 讀取。
