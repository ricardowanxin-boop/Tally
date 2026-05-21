import Foundation

enum SeedCatalog {
    private static let seedDate = Date(timeIntervalSince1970: 1_710_000_000)

    static let diningCategoryID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
    static let commuteCategoryID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
    static let shoppingCategoryID = UUID(uuidString: "33333333-3333-3333-3333-333333333333")!
    static let entertainmentCategoryID = UUID(uuidString: "44444444-4444-4444-4444-444444444444")!
    static let homeCategoryID = UUID(uuidString: "55555555-5555-5555-5555-555555555555")!
    static let medicalCategoryID = UUID(uuidString: "66666666-6666-6666-6666-666666666666")!
    static let incomeCategoryID = UUID(uuidString: "77777777-7777-7777-7777-777777777777")!
    static let otherCategoryID = UUID(uuidString: "88888888-8888-8888-8888-888888888888")!

    static var defaultCategories: [Category] {
        [
            category(id: diningCategoryID, name: "餐饮", icon: "fork.knife", tintHex: "#F97316", kind: .expense, sortOrder: 10),
            category(id: commuteCategoryID, name: "通勤", icon: "tram.fill", tintHex: "#0EA5E9", kind: .expense, sortOrder: 20),
            category(id: shoppingCategoryID, name: "购物", icon: "bag.fill", tintHex: "#EC4899", kind: .expense, sortOrder: 30),
            category(id: entertainmentCategoryID, name: "娱乐", icon: "gamecontroller.fill", tintHex: "#8B5CF6", kind: .expense, sortOrder: 40),
            category(id: homeCategoryID, name: "居家", icon: "house.fill", tintHex: "#14B8A6", kind: .expense, sortOrder: 50),
            category(id: medicalCategoryID, name: "医疗", icon: "cross.case.fill", tintHex: "#EF4444", kind: .expense, sortOrder: 60),
            category(id: incomeCategoryID, name: "收入", icon: "banknote.fill", tintHex: "#22C55E", kind: .income, sortOrder: 70),
            category(id: otherCategoryID, name: "其他", icon: "square.grid.2x2.fill", tintHex: "#94A3B8", kind: .expense, sortOrder: 80)
        ]
    }

    static var defaultCategoryRules: [CategoryRule] {
        let definitions: [(UUID, [String], Int)] = [
            (diningCategoryID, ["早餐", "午餐", "午饭", "晚餐", "宵夜", "咖啡", "奶茶", "外卖", "火锅", "烧烤", "餐厅", "汉堡", "肯德基", "麦当劳"], 120),
            (commuteCategoryID, ["地铁", "公交", "打车", "滴滴", "出租车", "通勤", "加油", "停车", "高速", "火车", "机票"], 110),
            (shoppingCategoryID, ["超市", "买菜", "购物", "淘宝", "京东", "拼多多", "商场", "衣服", "鞋子", "日用品", "数码"], 105),
            (entertainmentCategoryID, ["电影", "游戏", "ktv", "演出", "酒吧", "桌游", "旅游", "门票", "会员"], 95),
            (homeCategoryID, ["房租", "租金", "水电", "物业", "宽带", "家具", "家政", "清洁", "厨房", "居家"], 100),
            (medicalCategoryID, ["医院", "门诊", "药店", "药费", "体检", "挂号", "牙科", "医保"], 115),
            (incomeCategoryID, ["工资", "薪资", "奖金", "收入", "收款", "入账", "报销", "退款", "分红", "利息", "佣金"], 130),
            (otherCategoryID, ["转账", "红包", "礼物", "杂项", "备用", "其他"], 80)
        ]

        return definitions.flatMap { categoryID, keywords, basePriority in
            keywords.enumerated().map { index, keyword in
                CategoryRule(
                    id: UUID(),
                    categoryID: categoryID,
                    keyword: keyword,
                    priority: basePriority - index,
                    createdAt: seedDate,
                    updatedAt: seedDate
                )
            }
        }
    }

    private static func category(
        id: UUID,
        name: String,
        icon: String,
        tintHex: String,
        kind: RecordKind,
        sortOrder: Int
    ) -> Category {
        Category(
            id: id,
            name: name,
            icon: icon,
            tintHex: tintHex,
            kind: kind,
            sortOrder: sortOrder,
            isSystem: true,
            createdAt: seedDate,
            updatedAt: seedDate
        )
    }
}
