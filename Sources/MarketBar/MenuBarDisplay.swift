import Foundation

/// 菜单栏数字与浮动人物举牌共用的显示值。
struct MenuBarQuote: Equatable {
    let text: String
    let numericPrice: Double
    let isNegative: Bool?
}

/// 菜单栏那个数字显示什么：金价（原行为），或自选清单里的某只标的。
enum MenuBarDisplay: Equatable, Sendable {
    case gold
    case stock(code: String)

    /// UserDefaults 里的存储形式：空串（或没存过）= 金价，其余 = 腾讯行情代码。
    init(savedCode: String?) {
        let code = savedCode?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self = code.isEmpty ? .gold : .stock(code: code)
    }

    var savedCode: String {
        switch self {
        case .gold:
            return ""
        case .stock(let code):
            return code
        }
    }

    /// 菜单栏和举牌第一行共用的显示值。
    ///
    /// 股票直接用行情接口格式化好的价格（ETF 的 0.349 不能被抹成 0.35）；
    /// 还没拿到这只的报价就用 `--` 占位，绝不能拿金价顶上。
    func quote(
        goldPrice: Double,
        goldIsNegative: Bool?,
        quotes: [String: StockQuote]
    ) -> MenuBarQuote {
        switch self {
        case .gold:
            return MenuBarQuote(
                text: String(format: "%.2f", goldPrice),
                numericPrice: goldPrice,
                isNegative: goldIsNegative
            )
        case .stock(let code):
            guard let quote = quotes[code] else {
                return MenuBarQuote(text: "--", numericPrice: 0, isNegative: nil)
            }
            // 跌了 → 难过；涨了/平盘/还没报价 → 开心（和金价原来的判断一致）
            let direction: Bool? = quote.raise < 0 ? true : (quote.raise > 0 ? false : nil)
            return MenuBarQuote(
                text: quote.price,
                numericPrice: quote.numericPrice ?? 0,
                isNegative: direction
            )
        }
    }

    /// 只要文字时的便捷入口。
    func title(goldPrice: Double, quotes: [String: StockQuote]) -> String {
        quote(goldPrice: goldPrice, goldIsNegative: nil, quotes: quotes).text
    }
}
