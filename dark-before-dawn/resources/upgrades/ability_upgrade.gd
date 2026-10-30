extends Resource
class_name AbilityUpgrade

## 升级稀有度：普通（白框）/ 稀有（蓝框）/ 罕见（紫框）
## 普通 = 纯数值强化；稀有 = 新机制/强力补强；罕见 = 能直接改变战局的大幅强化
enum Rarity { COMMON, RARE, EPIC }

@export var id: String
@export var max_quantity: int
@export var name: String
## 卡片默认显示的文字（风味描述）
@export_multiline var description: String
## 鼠标悬停时切换显示的文字（具体效果）
@export_multiline var effect_description: String
## 稀有度，决定卡片边框颜色与出现概率
@export var rarity: Rarity = Rarity.COMMON
