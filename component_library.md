# Tally 组件库

## 已定义核心组件

- `Summary/Hero Card`
  - 用于首页顶部本月支出概览
- `Action/Primary Button`
  - 用于首页主入口、快速记账保存按钮
- `Action/Input Method`
  - 用于文本、语音、拍照等输入方式
- `Data/Record Row`
  - 用于最近记录列表
- `Tag/Category Chip`
  - 用于分类标签与轻筛选
- `Data/Stat Card`
  - 用于统计页的小型数据块
- `Monetization/Pro Card`
  - 用于我的页的 Pro 入口

## 组件设计原则

- 尽量一眼可懂，不需要解释
- 优先减少视觉噪音
- CTA 明显，但不粗暴
- 列表项简洁，重点只保留类别、提示、金额、时间
- 图表组件保持轻量，不引入复杂报表逻辑

## 页面复用关系

- 首页：`Hero Card`、`Primary Button`、`Record Row`
- 快速记账页：`Primary Button`、`Input Method`、`Category Chip`
- 统计页：`Stat Card`
- 我的页：`Pro Card`
