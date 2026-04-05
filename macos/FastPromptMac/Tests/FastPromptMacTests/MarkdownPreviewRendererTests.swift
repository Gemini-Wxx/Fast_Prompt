import XCTest
@testable import FastPromptMac

final class MarkdownPreviewRendererTests: XCTestCase {
    func testRenderTableProducesHTMLTable() {
        let markdown = """
        | 姓名 | 分数 |
        | --- | --- |
        | 张三 | 90 |
        | 李四 | 88 |
        """

        let html = MarkdownPreviewRenderer.renderHTML(from: markdown)

        XCTAssertTrue(html.contains("<table"))
        XCTAssertTrue(html.contains("<th>姓名</th>"))
        XCTAssertTrue(html.contains("<td>张三</td>"))
        XCTAssertTrue(html.contains("<td>88</td>"))
    }

    func testRenderParagraphEscapesHTML() {
        let markdown = "<script>alert(1)</script>"

        let html = MarkdownPreviewRenderer.renderHTML(from: markdown)

        XCTAssertTrue(html.contains("&lt;script&gt;alert(1)&lt;/script&gt;"))
        XCTAssertFalse(html.contains("<script>alert(1)</script>"))
    }

    func testRenderHeadingsAndLists() {
        let markdown = """
        # 大标题

        - 第一项
        - 第二项

        1. 步骤一
        2. 步骤二
        """

        let html = MarkdownPreviewRenderer.renderHTML(from: markdown)

        XCTAssertTrue(html.contains("<h1>大标题</h1>"))
        XCTAssertTrue(html.contains("<ul><li>第一项</li><li>第二项</li></ul>"))
        XCTAssertTrue(html.contains("<ol><li>步骤一</li><li>步骤二</li></ol>"))
    }

    func testRenderInlineFormats() {
        let markdown = "这是 **粗体**、*斜体*、`code` 和 [链接](https://example.com)"
        let html = MarkdownPreviewRenderer.renderHTML(from: markdown)

        XCTAssertTrue(html.contains("<strong>粗体</strong>"))
        XCTAssertTrue(html.contains("<em>斜体</em>"))
        XCTAssertTrue(html.contains("<code>code</code>"))
        XCTAssertTrue(html.contains("<a href=\"https://example.com\">链接</a>"))
    }

    func testRenderIndentedListAddsVisualIndent() {
        let markdown = """
        - 一级
          - 二级
        """
        let html = MarkdownPreviewRenderer.renderHTML(from: markdown)

        XCTAssertTrue(html.contains("<li>一级</li>"))
        XCTAssertTrue(html.contains("<li style=\"margin-left: 1.15em\">二级</li>"))
    }
}
