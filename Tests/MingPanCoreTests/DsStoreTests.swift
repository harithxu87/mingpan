import Foundation
import Testing
@testable import MingPanCore

@Suite("Finder 放回元数据")
struct DsStoreTests {
    @Test("解析 Trash .DS_Store 的 ptbN 和 ptbL")
    func parsesPutBackFixture() throws {
        let url = try #require(
            Bundle.module.url(
                forResource: "putback",
                withExtension: "DS_Store",
                subdirectory: "Fixtures"
            )
        )
        let records = DsStoreParser.putBackRecords(data: try Data(contentsOf: url))
        #expect(records.count == 2)

        let letter = try #require(records.first { $0.trashName == "Reference Letter.png" })
        #expect(letter.originalName == "Reference Letter.png")
        #expect(letter.originalPath == "/Users/4n6h4x0r/Downloads/Reference Letter.png")

        let report = try #require(records.first { $0.trashName == "report 2.pdf" })
        #expect(report.originalName == "report.pdf")
        #expect(report.originalPath == "/Users/4n6h4x0r/Documents/report.pdf")
    }

    @Test("坏数据不会导致崩溃")
    func rejectsInvalidData() {
        #expect(DsStoreParser.putBackRecords(data: Data()).isEmpty)
        #expect(DsStoreParser.putBackRecords(data: Data(repeating: 0, count: 64)).isEmpty)
    }
}
