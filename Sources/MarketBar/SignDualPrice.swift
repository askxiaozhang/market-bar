import Foundation

/// 举牌「双股价格」模式：从自选清单（含持仓）里选两只，牌子上下两行同时显示它们的现价。
///
/// 只有两个槽位都选了、且不是同一只时才生效；否则退回原来的
/// 「菜单栏显示那个价格 + 持仓当日盈亏」两行。
struct SignDualPrice: Equatable, Sendable {
    var firstCode: String?
    var secondCode: String?

    static let off = SignDualPrice()

    init(firstCode: String? = nil, secondCode: String? = nil) {
        self.firstCode = Self.normalized(firstCode)
        self.secondCode = Self.normalized(secondCode)
    }

    /// UserDefaults 里的存储形式：["第一行代码", "第二行代码"]；空串 / 缺项 = 没选。
    init(savedCodes: [String]) {
        self.init(
            firstCode: savedCodes.indices.contains(0) ? savedCodes[0] : nil,
            secondCode: savedCodes.indices.contains(1) ? savedCodes[1] : nil
        )
    }

    private static func normalized(_ code: String?) -> String? {
        guard let code = code?.trimmingCharacters(in: .whitespacesAndNewlines), !code.isEmpty else { return nil }
        return code
    }

    var savedCodes: [String] {
        if firstCode == nil && secondCode == nil { return [] }
        return [firstCode ?? "", secondCode ?? ""]
    }

    var isActive: Bool {
        guard let firstCode, let secondCode else { return false }
        return firstCode != secondCode
    }

    /// 两行文字。未选满两只（或两只相同）时返回 nil —— 调用方回退到普通模式。
    /// 选好了但还没拿到行情时用 `--` 占位，不回退、也不拿别的数字顶上。
    func lineTexts(quotes: [String: StockQuote]) -> (first: String, second: String)? {
        guard isActive, let firstCode, let secondCode else { return nil }
        return (quotes[firstCode]?.price ?? "--", quotes[secondCode]?.price ?? "--")
    }

    /// 选第一行。若选的正是第二行那只，就把两行对调，避免同一个代码占两行。
    mutating func selectFirst(_ code: String) {
        let code = Self.normalized(code)
        if code != nil, code == secondCode { secondCode = firstCode }
        firstCode = code
    }

    /// 选第二行。规则同 `selectFirst`。
    mutating func selectSecond(_ code: String) {
        let code = Self.normalized(code)
        if code != nil, code == firstCode { firstCode = secondCode }
        secondCode = code
    }

    /// 自选清单变了以后清掉不在清单里的代码。返回有没有改动。
    @discardableResult
    mutating func prune(keeping codes: Set<String>) -> Bool {
        let before = self
        if let firstCode, !codes.contains(firstCode) { self.firstCode = nil }
        if let secondCode, !codes.contains(secondCode) { self.secondCode = nil }
        return self != before
    }
}

/// 举牌双股两行右侧的「目标价」：按行情代码存，换股票后旧目标不会跑到新股票旁边。
///
/// 只是给自己看的备忘，不触发提醒/通知。
struct SignPriceTargets: Equatable, Sendable {
    private(set) var values: [String: Double] = [:]

    init(values: [String: Double] = [:]) {
        for (code, value) in values where value.isFinite && value > 0 {
            self.values[code] = value
        }
    }

    func target(for code: String?) -> Double? {
        guard let code else { return nil }
        return values[code]
    }

    mutating func set(_ value: Double?, for code: String) {
        if let value, value.isFinite, value > 0 {
            values[code] = value
        } else {
            values.removeValue(forKey: code)
        }
    }

    /// 人类可读的目标价文本：最多三位小数，多余的 0 去掉（3.00 → "3"，2.821 → "2.821"）。
    static func displayText(_ value: Double) -> String {
        var text = String(format: "%.3f", value)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }
}
