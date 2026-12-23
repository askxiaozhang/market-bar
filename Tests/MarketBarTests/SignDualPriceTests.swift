import AppKit
import XCTest

@testable import MarketBar

final class SignDualPriceTests: XCTestCase {
    private func quote(code: String, price: String) -> StockQuote {
        StockQuote(
            code: code,
            name: "测试标的",
            price: price,
            raise: 0.01,
            raisePercent: 0.001,
            volume: 0,
            sessionDate: "2026-12-21"
        )
    }

    func testMissingOrEmptySavedCodesMeanOff() {
        XCTAssertEqual(SignDualPrice(savedCodes: []), .off)
        XCTAssertEqual(SignDualPrice(savedCodes: ["", "  "]), .off)
        XCTAssertFalse(SignDualPrice(savedCodes: []).isActive)
        XCTAssertEqual(SignDualPrice(firstCode: "sz159509").savedCodes.first, "sz159509")
    }

    func testSavedCodesRoundTrip() {
        let dual = SignDualPrice(firstCode: "sz159509", secondCode: "sh513290")
        XCTAssertEqual(dual.savedCodes, ["sz159509", "sh513290"])
        XCTAssertEqual(SignDualPrice(savedCodes: dual.savedCodes), dual)
        XCTAssertTrue(dual.isActive)
    }

    func testOnlyOneSelectedIsNotActive() {
        let dual = SignDualPrice(firstCode: "sz159509")
        XCTAssertFalse(dual.isActive)
        XCTAssertNil(dual.lineTexts(quotes: [:]))
        // 已选的那一只仍要记着，菜单里能继续选第二行
        XCTAssertEqual(dual.savedCodes, ["sz159509", ""])
        XCTAssertEqual(SignDualPrice(savedCodes: dual.savedCodes).firstCode, "sz159509")
    }

    func testSameCodeTwiceIsNotActive() {
        let dual = SignDualPrice(firstCode: "sz159509", secondCode: "sz159509")
        XCTAssertFalse(dual.isActive)
        XCTAssertNil(dual.lineTexts(quotes: ["sz159509": quote(code: "sz159509", price: "2.821")]))
    }

    func testLineTextsShowBothQuotesAndUseDashesWhenMissing() {
        let dual = SignDualPrice(firstCode: "sz159509", secondCode: "sh513290")
        let quotes = [
            "sz159509": quote(code: "sz159509", price: "2.821"),
            "sh513290": quote(code: "sh513290", price: "1.070"),
        ]
        let texts = dual.lineTexts(quotes: quotes)
        XCTAssertEqual(texts?.first, "2.821")
        XCTAssertEqual(texts?.second, "1.070")

        let partial = dual.lineTexts(quotes: ["sz159509": quote(code: "sz159509", price: "2.821")])
        XCTAssertEqual(partial?.first, "2.821")
        XCTAssertEqual(partial?.second, "--")
    }

    func testSelectingTheOtherSlotsCodeSwapsThem() {
        var dual = SignDualPrice(firstCode: "sz159509", secondCode: "sh513290")
        dual.selectFirst("sh513290")
        XCTAssertEqual(dual.firstCode, "sh513290")
        XCTAssertEqual(dual.secondCode, "sz159509")
        XCTAssertTrue(dual.isActive)
    }

    func testPruneDropsCodesNoLongerInTheWatchlist() {
        var dual = SignDualPrice(firstCode: "sz159509", secondCode: "sh513290")
        XCTAssertFalse(dual.prune(keeping: Set(["sz159509", "sh513290"])))
        XCTAssertTrue(dual.prune(keeping: Set(["sz159509"])))
        XCTAssertEqual(dual.firstCode, "sz159509")
        XCTAssertNil(dual.secondCode)
        XCTAssertFalse(dual.isActive)
    }

    // MARK: - 双股牌面排版

    @MainActor
    func testDualPriceHalvesStayInsideEverySignRect() {
        for option in FloatingCharacterSizeOption.allCases {
            let bounds = NSRect(origin: .zero, size: option.size)
            for pose in FloatingCharacterPose.allCases {
                let signRect = FloatingCharacterView.signRect(in: bounds, normalized: pose.normalizedSignRect)
                    .insetBy(dx: FloatingCharacterView.signTextInset.width, dy: FloatingCharacterView.signTextInset.height)
                assertDualLayout(signRect: signRect)
            }
        }
    }

    private func assertDualLayout(signRect: NSRect, file: StaticString = #filePath, line: UInt = #line) {
        let sizes = FloatingCharacterSignLayout.dualPriceSizes(in: signRect)
        XCTAssertGreaterThan(sizes.first.width, 0, file: file, line: line)
        XCTAssertGreaterThan(sizes.first.height, 0, file: file, line: line)
        XCTAssertEqual(sizes.first.height, sizes.second.height, accuracy: 0.001, file: file, line: line)
        XCTAssertEqual(
            sizes.first.height + sizes.second.height + FloatingCharacterSignLayout.gap(in: signRect),
            signRect.height,
            accuracy: 0.001,
            file: file,
            line: line
        )

        let origins = FloatingCharacterSignLayout.drawOrigins(
            priceSize: sizes.first,
            profitSize: sizes.second,
            in: signRect
        )
        guard let secondOrigin = origins.profit else {
            return XCTFail("双股模式必须给出第二行的绘制原点", file: file, line: line)
        }
        XCTAssertGreaterThanOrEqual(
            origins.price.y,
            secondOrigin.y + sizes.second.height - 0.001,
            "第二行不能压到第一行",
            file: file,
            line: line
        )
    }

    @MainActor
    func testDualPriceFontsFitTheirHalves() {
        let bounds = NSRect(origin: .zero, size: FloatingCharacterSizeOption.standard.size)
        for pose in FloatingCharacterPose.allCases {
            let signRect = FloatingCharacterView.signRect(in: bounds, normalized: pose.normalizedSignRect)
                .insetBy(dx: FloatingCharacterView.signTextInset.width, dy: FloatingCharacterView.signTextInset.height)
            let sizes = FloatingCharacterSignLayout.dualPriceSizes(in: signRect)
            for text in ["2.821", "1.070", "1049.59", "385.20"] {
                for (box, size) in [(sizes.first, FloatingCharacterView.fittedFontSize(for: text, in: sizes.first)),
                                    (sizes.second, FloatingCharacterView.fittedFontSize(for: text, in: sizes.second))] {
                    let measured = (text as NSString).size(
                        withAttributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: size, weight: .bold)]
                    )
                    XCTAssertLessThanOrEqual(measured.width, box.width + 1, text)
                    XCTAssertLessThanOrEqual(measured.height, box.height + 1, text)
                    XCTAssertGreaterThanOrEqual(size, 1)
                }
            }
        }
    }

    // MARK: - 目标价

    func testTargetsAreStoredByCodeAndIgnoreInvalidValues() {
        var targets = SignPriceTargets(values: ["sz159509": 3.0, "bad": -1, "nan": .nan])
        XCTAssertEqual(targets.target(for: "sz159509"), 3.0)
        XCTAssertNil(targets.target(for: "bad"))
        XCTAssertNil(targets.target(for: "nan"))

        targets.set(2.5, for: "sh513290")
        XCTAssertEqual(targets.target(for: "sh513290"), 2.5)
        targets.set(0, for: "sh513290")
        XCTAssertNil(targets.target(for: "sh513290"))
        targets.set(nil, for: "sz159509")
        XCTAssertNil(targets.target(for: "sz159509"))
    }

    func testTargetDisplayTextTrimsTrailingZeros() {
        XCTAssertEqual(SignPriceTargets.displayText(3), "3")
        XCTAssertEqual(SignPriceTargets.displayText(3.10), "3.1")
        XCTAssertEqual(SignPriceTargets.displayText(2.821), "2.821")
        XCTAssertEqual(SignPriceTargets.displayText(0.349), "0.349")
    }

    @MainActor
    func testDualPriceRowWithTargetStillFitsItsHalf() {
        let bounds = NSRect(origin: .zero, size: FloatingCharacterSizeOption.standard.size)
        for pose in FloatingCharacterPose.allCases {
            let signRect = FloatingCharacterView.signRect(in: bounds, normalized: pose.normalizedSignRect)
                .insetBy(dx: FloatingCharacterView.signTextInset.width, dy: FloatingCharacterView.signTextInset.height)
            let sizes = FloatingCharacterSignLayout.dualPriceSizes(in: signRect)
            for (price, target) in [("2.785", "3"), ("2.024", "2.2"), ("1049.59", "1200")] {
                let attributed = FloatingCharacterView.dualPriceAttributedString(
                    price: price,
                    targetText: target,
                    in: sizes.first,
                    inkColor: .labelColor
                )
                XCTAssertEqual(attributed.string, "\(price)  目标 \(target)")
                let measured = attributed.size()
                XCTAssertLessThanOrEqual(measured.width, sizes.first.width + 1, "\(price) + \(target) 太宽")
                XCTAssertLessThanOrEqual(measured.height, sizes.first.height + 1, "\(price) + \(target) 太高")
            }
        }
    }
}
