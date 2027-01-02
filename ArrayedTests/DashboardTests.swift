import Foundation
import Testing

@testable import Arrayed

@Suite("Dashboard")
struct DashboardTests {
    @Test(
        "Tiles use one column on iPhone and more on iPad", arguments: [(343, 1), (361, 1), (736, 2), (992, 3), (0, 1)])
    func columns(width: Int, count: Int) {
        #expect(ColumnsLayout().columnCount(in: CGFloat(width)) == count)
    }

    @Test("The uptime is absent if the clock of the server is ahead")
    func uptime() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(Uptime.text(from: now.addingTimeInterval(60), to: now) == nil)
        #expect(Uptime.text(from: now.addingTimeInterval(-3 * 86_400), to: now)?.contains("3") == true)
        #expect(Uptime.text(from: now.addingTimeInterval(-7200), to: now)?.contains("2") == true)
    }
}
