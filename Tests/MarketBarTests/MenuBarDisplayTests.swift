import XCTest

@testable import MarketBar

final class MenuBarDisplayTests: XCTestCase {
    private func quote(code: String, price: String, raise: Double = 0.141) -> StockQuote {
        StockQuote(
            code: code,
            name: "纳指科技ETF景顺",
            price: price,
            raise: raise,
            raisePercent: 0.0526,
            volume: 4_967_166,
            sessionDate: "2026-12-21"
        )
    }

    func testMissingSavedCodeMeansGold() {
        XCTAssertEqual(MenuBarDisplay(savedCode: nil), .gold)
        XCTAssertEqual(MenuBarDisplay(savedCode: ""), .gold)
        XCTAssertEqual(MenuBarDisplay(savedCode: "   "), .gold)
    }

    func testSavedCodeRoundTripsThroughDefaultsString() {
        let display = MenuBarDisplay(savedCode: "sz159509")
        XCTAssertEqual(display, .stock(code: "sz159509"))
        XCTAssertEqual(display.savedCode, "sz159509")
        XCTAssertEqual(MenuBarDisplay.gold.savedCode, "")
    }

    func testGoldTitleKeepsTwoDecimals() {
        let display = MenuBarDisplay.gold
        XCTAssertEqual(
            display.title(goldPrice: 1049.588, quotes: ["sz159509": quote(code: "sz159509", price: "2.821")]),
            "1049.59"
        )
    }

    func testStockTitleUsesQuotePriceAsFormatted() {
        let display = MenuBarDisplay.stock(code: "sz159509")
        let quotes = ["sz159509": quote(code: "sz159509", price: "2.821")]

        XCTAssertEqual(display.title(goldPrice: 1049.588, quotes: quotes), "2.821")
        XCTAssertNotEqual(display.title(goldPrice: 1049.588, quotes: quotes), "1049.59")
    }

    func testStockWithoutQuoteShowsDashesInsteadOfGold() {
        let display = MenuBarDisplay.stock(code: "sz159509")
        XCTAssertEqual(display.title(goldPrice: 1049.588, quotes: [:]), "--")
        XCTAssertEqual(display.title(goldPrice: 1049.588, quotes: ["sh000001": quote(code: "sh000001", price: "4000.1")]), "--")
    }

    func testStockQuoteFeedsSignTextNumericPriceAndDirection() {
        let display = MenuBarDisplay.stock(code: "sz159509")
        let quoted = display.quote(
            goldPrice: 1049.588,
            goldIsNegative: false,
            quotes: ["sz159509": quote(code: "sz159509", price: "2.821", raise: 0.141)]
        )
        XCTAssertEqual(quoted.text, "2.821")
        XCTAssertEqual(quoted.numericPrice, 2.821, accuracy: 0.000_001)
        XCTAssertEqual(quoted.isNegative, false)

        let falling = display.quote(
            goldPrice: 1049.588,
            goldIsNegative: false,
            quotes: ["sz159509": quote(code: "sz159509", price: "2.700", raise: -0.121)]
        )
        XCTAssertEqual(falling.isNegative, true)
    }

    func testStockWithoutQuoteHasNoDirectionAndZeroNumericPrice() {
        let quoted = MenuBarDisplay.stock(code: "sz159509").quote(
            goldPrice: 1049.588,
            goldIsNegative: false,
            quotes: [:]
        )
        XCTAssertEqual(quoted.text, "--")
        XCTAssertEqual(quoted.numericPrice, 0)
        XCTAssertNil(quoted.isNegative)
    }

    func testGoldQuoteKeepsGoldDirectionForSign() {
        let quoted = MenuBarDisplay.gold.quote(
            goldPrice: 1049.588,
            goldIsNegative: true,
            quotes: ["sz159509": quote(code: "sz159509", price: "2.821")]
        )
        XCTAssertEqual(quoted.text, "1049.59")
        XCTAssertEqual(quoted.numericPrice, 1049.588, accuracy: 0.000_001)
        XCTAssertEqual(quoted.isNegative, true)
    }
}
