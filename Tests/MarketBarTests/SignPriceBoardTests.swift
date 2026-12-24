import AppKit
import XCTest

@testable import MarketBar

final class SignPriceBoardTests: XCTestCase {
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

    func testInitTrimsAndDeduplicatesKeepingOrder() {
        let board = SignPriceBoard(codes: [" sz159509 ", "sh513290", "sz159509", "", "  "])
        XCTAssertEqual(board.codes, ["sz159509", "sh513290"])
        XCTAssertTrue(board.isActive)
        XCTAssertEqual(SignPriceBoard(codes: []), .off)
        XCTAssertFalse(SignPriceBoard().isActive)
    }

    func testSingleStockIsAlreadyActive() {
        let board = SignPriceBoard(codes: ["sz159509"])
        XCTAssertTrue(board.isActive)
        XCTAssertEqual(board.savedCodes, ["sz159509"])
        XCTAssertEqual(SignPriceBoard(savedCodes: board.savedCodes), board)
    }

    func testSavedCodesRoundTripThreeStocks() {
        let board = SignPriceBoard(codes: ["sz159509", "sh513290", "sh600036"])
        XCTAssertEqual(board.savedCodes, ["sz159509", "sh513290", "sh600036"])
        XCTAssertEqual(SignPriceBoard(savedCodes: board.savedCodes), board)
    }

    func testToggleAddsToEndAndRemovesKeepingOrder() {
        var board = SignPriceBoard(codes: ["sz159509", "sh513290"])
        board.toggle("sh600036")
        XCTAssertEqual(board.codes, ["sz159509", "sh513290", "sh600036"])
        board.toggle("sh513290")
        XCTAssertEqual(board.codes, ["sz159509", "sh600036"])
        board.toggle("sh513290")
        XCTAssertEqual(board.codes, ["sz159509", "sh600036", "sh513290"])
    }

    func testPruneDropsCodesNoLongerInTheWatchlist() {
        var board = SignPriceBoard(codes: ["sz159509", "sh513290", "sh600036"])
        XCTAssertFalse(board.prune(keeping: Set(["sz159509", "sh513290", "sh600036"])))
        XCTAssertTrue(board.prune(keeping: Set(["sz159509", "sh600036"])))
        XCTAssertEqual(board.codes, ["sz159509", "sh600036"])
        board.removeAll()
        XCTAssertEqual(board, .off)
    }

    func testRowsShowQuotesAndAttachTargetsByCode() {
        let board = SignPriceBoard(codes: ["sz159509", "sh513290", "sh600036"])
        var targets = SignPriceTargets()
        targets.set(2.779, for: "sz159509")
        targets.set(42, for: "sh600036")
        targets.set(99, for: "not-in-board")

        let quotes = [
            "sz159509": quote(code: "sz159509", price: "2.785"),
            "sh513290": quote(code: "sh513290", price: "2.02"),
        ]
        let rows = board.rows(quotes: quotes, targets: targets)
        XCTAssertEqual(rows.map(\.code), ["sz159509", "sh513290", "sh600036"])
        XCTAssertEqual(rows.map(\.price), ["2.785", "2.02", "--"])
        XCTAssertEqual(rows.map(\.targetText), ["2.779", nil, "42"])
        XCTAssertEqual(SignPriceBoard().rows(quotes: quotes, targets: targets), [])
    }

    func testRowsUseDashWhenAQuoteIsMissingNotGoldOrAnotherStock() {
        let board = SignPriceBoard(codes: ["sz159509", "sh513290"])
        let rows = board.rows(quotes: ["sh513290": quote(code: "sh513290", price: "2.02")], targets: SignPriceTargets())
        XCTAssertEqual(rows.first?.price, "--")
        XCTAssertEqual(rows.last?.price, "2.02")
    }

    // MARK: - 多行牌面排版

    @MainActor
    func testRowSizesFillTheSignForOneToFiveRows() {
        for option in FloatingCharacterSizeOption.allCases {
            let bounds = NSRect(origin: .zero, size: option.size)
            for pose in FloatingCharacterPose.allCases {
                let signRect = FloatingCharacterView.signRect(in: bounds, normalized: pose.normalizedSignRect)
                    .insetBy(dx: FloatingCharacterView.signTextInset.width, dy: FloatingCharacterView.signTextInset.height)
                for count in 1...5 {
                    let sizes = FloatingCharacterSignLayout.rowSizes(in: signRect, count: count)
                    XCTAssertEqual(sizes.count, count)
                    XCTAssertTrue(sizes.allSatisfy { $0.height > 0 && abs($0.width - signRect.width) < 0.001 })
                    let total = sizes.reduce(0) { $0 + $1.height }
                        + FloatingCharacterSignLayout.gap(in: signRect) * CGFloat(count - 1)
                    XCTAssertEqual(total, signRect.height, accuracy: 0.001)

                    let origins = FloatingCharacterSignLayout.drawOrigins(rowSizes: sizes, in: signRect)
                    XCTAssertEqual(origins.count, count)
                    for index in 0..<(count - 1) {
                        XCTAssertGreaterThanOrEqual(
                            origins[index].y,
                            origins[index + 1].y + sizes[index + 1].height - 0.001,
                            "第 \(index + 1) 行不能压到下一行"
                        )
                    }
                    XCTAssertGreaterThanOrEqual(origins.last!.y, signRect.minY - 0.001)
                    XCTAssertLessThanOrEqual(origins.first!.y + sizes.first!.height, signRect.maxY + 0.001)
                }
            }
        }
    }

    @MainActor
    func testSingleRowLayoutMatchesTheOldCentering() {
        let signRect = NSRect(x: 20, y: 30, width: 90, height: 28)
        let sizes = FloatingCharacterSignLayout.rowSizes(in: signRect, count: 1)
        XCTAssertEqual(sizes, [signRect.size])
        let origins = FloatingCharacterSignLayout.drawOrigins(rowSizes: sizes, in: signRect)
        XCTAssertEqual(origins, [NSPoint(x: signRect.midX - 45, y: signRect.midY - 14)])
    }

    @MainActor
    func testThreeRowBoardWithTargetsFitsEveryHalf() {
        let bounds = NSRect(origin: .zero, size: FloatingCharacterSizeOption.standard.size)
        for pose in FloatingCharacterPose.allCases {
            let signRect = FloatingCharacterView.signRect(in: bounds, normalized: pose.normalizedSignRect)
                .insetBy(dx: FloatingCharacterView.signTextInset.width, dy: FloatingCharacterView.signTextInset.height)
            let sizes = FloatingCharacterSignLayout.rowSizes(in: signRect, count: 3)
            let inputs = [("2.785", "2.779"), ("2.02", "2.2"), ("1049.59", "1200")]
            let attributed = zip(inputs, sizes).map { input, size in
                FloatingCharacterView.boardRowAttributedString(
                    price: input.0,
                    targetText: input.1,
                    in: size,
                    inkColor: .labelColor
                )
            }
            for (index, row) in attributed.enumerated() {
                XCTAssertEqual(row.string, "\(inputs[index].0)  目标 \(inputs[index].1)")
                let measured = row.size()
                XCTAssertLessThanOrEqual(measured.width, sizes[index].width + 1)
                XCTAssertLessThanOrEqual(measured.height, sizes[index].height + 1)
            }
            let origins = FloatingCharacterSignLayout.drawOrigins(rowSizes: attributed.map { $0.size() }, in: signRect)
            for index in 0..<2 {
                XCTAssertGreaterThanOrEqual(origins[index].y, origins[index + 1].y + attributed[index + 1].size().height - 0.001)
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
}
