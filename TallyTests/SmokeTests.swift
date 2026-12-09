import Testing
@testable import Tally

struct SmokeTests {
    @Test("Project builds and test harness runs")
    func harnessRuns() {
        #expect(Bool(true))
    }
}
