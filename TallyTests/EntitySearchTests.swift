import Foundation
import Testing
@testable import Tally

@Suite("实体搜索")
struct EntitySearchTests {
    private struct Item: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String?
    }

    @Test("空查询返回全部")
    func emptyQueryReturnsAll() {
        let items = [
            Item(title: "产品发布", subtitle: nil),
            Item(title: "写作", subtitle: nil)
        ]
        #expect(EntitySearch.filter(items, query: "", label: { $0.title }).count == 2)
        #expect(EntitySearch.filter(items, query: "   ", label: { $0.title }).count == 2)
    }

    @Test("按名称大小写不敏感匹配")
    func matchesLabelCaseInsensitively() {
        let items = [
            Item(title: "Launch Plan", subtitle: nil),
            Item(title: "写作", subtitle: nil)
        ]
        let result = EntitySearch.filter(items, query: "launch", label: { $0.title })
        #expect(result.map(\.title) == ["Launch Plan"])
    }

    @Test("按副标题匹配")
    func matchesSubtitle() {
        let items = [
            Item(title: "产品发布", subtitle: "工作"),
            Item(title: "阅读", subtitle: "个人")
        ]
        let result = EntitySearch.filter(items, query: "个人", label: { $0.title }, subtitle: { $0.subtitle })
        #expect(result.map(\.title) == ["阅读"])
    }

    @Test("无匹配时返回空")
    func noMatchReturnsEmpty() {
        let items = [Item(title: "产品发布", subtitle: nil)]
        #expect(EntitySearch.filter(items, query: "zzz", label: { $0.title }).isEmpty)
    }
}
