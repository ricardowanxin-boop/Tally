# Tally 设计系统说明

## 色彩

- `Canvas`：`#F6F5F0`
- `Surface`：`#FFFFFF`
- `Surface Soft`：`#EEF4F0`
- `Primary`：`#62B39A`
- `Primary Deep`：`#2F6C5C`
- `Primary Mist`：`#D9EEE5`
- `Text`：`#1F2A25`
- `Text Secondary`：`#6B756F`
- `Border`：`#DCE4DD`
- `Trend Coral`：`#F4A58A`

## 字体

Figma 内最终采用 `Noto Sans SC` 渲染中文文案，以避免 `SF Pro` 对中文字符缺字导致的可视问题。

字阶：

- `Display/Large`：34 / 40
- `Title/Large`：28 / 34
- `Title/Medium`：22 / 28
- `Headline/Medium`：18 / 24
- `Body/Large`：16 / 22
- `Body/Medium`：14 / 20
- `Label/Medium`：13 / 18
- `Caption`：12 / 16

## 间距与圆角

- 基础栅格：8pt
- 常用内边距：16 / 18 / 20 / 24
- 常用圆角：
  - 18：小胶囊与次级卡片
  - 22：按钮、小卡片
  - 24：主卡片
  - 28：强调卡片
  - 44：整机外框展示

## 阴影

- 卡片阴影为轻阴影，只用于主卡和强调卡
- 不追求浮夸层级，优先依赖明度对比与边框

## 风格原则

- 卡片式布局优先
- 大面积使用暖白底与浅绿辅助色
- 主色仅用于关键 CTA、趋势高亮、选中态
- 所有反馈都要“温和”，不要警告式口吻
