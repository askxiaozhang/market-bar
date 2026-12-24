import Foundation

/// 举牌多股模式：从自选清单里选 n 只，牌子有几只就画几行现价。
///
/// 空列表 = 不启用，回到原来的「菜单栏显示的那个价格 + 持仓当日盈亏」。
struct SignPriceBoard: Equatable, Sendable {
    /// 按显示顺序（勾选顺序）排列的行情代码；构造时去空白并去重。
    private(set) var codes: [String]

    init(codes: [String] = []) {
        var seen = Set<String>()
        var result: [String] = []
        for raw in codes {
            let code = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !code.isEmpty, seen.insert(code).inserted else { continue }
            result.append(code)
        }
        self.codes = result
    }

    /// UserDefaults 里的存储形式：["代码1", "代码2", …]；空串 / 重复项会被去掉。
    init(savedCodes: [String]) {
        self.init(codes: savedCodes)
    }

    static let off = SignPriceBoard()

    var savedCodes: [String] { codes }

    var isActive: Bool { !codes.isEmpty }

    /// 在列表里就移除，不在就加到末尾（其余行的顺序不变）。
    mutating func toggle(_ code: String) {
        let code = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else { return }
        if let index = codes.firstIndex(of: code) {
            codes.remove(at: index)
        } else {
            codes.append(code)
        }
    }

    mutating func removeAll() {
        codes.removeAll()
    }

    /// 自选清单变了以后清掉不在清单里的代码。返回有没有改动。
    @discardableResult
    mutating func prune(keeping allowed: Set<String>) -> Bool {
        let before = self
        codes.removeAll { !allowed.contains($0) }
        return self != before
    }

    /// 当前每行要显示什么（代码、现价 / 占位、可选目标文字）。空列表返回 []。
    /// 选了但还没拿到行情时用 `--` 占位，不回退、也不拿别的数字顶上。
    func rows(quotes: [String: StockQuote], targets: SignPriceTargets) -> [SignBoardRow] {
        codes.map { code in
            SignBoardRow(
                code: code,
                price: quotes[code]?.price ?? "--",
                targetText: targets.target(for: code).map(SignPriceTargets.displayText)
            )
        }
    }
}

/// 举牌多股一行：价格文字 + 右侧可选目标价文字。
struct SignBoardRow: Equatable, Sendable {
    let code: String
    let price: String
    let targetText: String?

    init(code: String = "", price: String, targetText: String? = nil) {
        self.code = code
        self.price = price
        self.targetText = targetText
    }
}

/// 举牌多股每行右侧的「目标价」：按行情代码存，换股票后旧目标不会跑到新股票旁边。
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
