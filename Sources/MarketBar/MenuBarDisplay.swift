import Foundation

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

    /// 菜单栏标题。
    ///
    /// 股票直接用行情接口格式化好的价格（ETF 的 0.349 不能被抹成 0.35）；
    /// 还没拿到这只的报价就用 `--` 占位，绝不能拿金价顶上。
    func title(goldPrice: Double, quotes: [String: StockQuote]) -> String {
        switch self {
        case .gold:
            return String(format: "%.2f", goldPrice)
        case .stock(let code):
            return quotes[code]?.price ?? "--"
        }
    }
}
