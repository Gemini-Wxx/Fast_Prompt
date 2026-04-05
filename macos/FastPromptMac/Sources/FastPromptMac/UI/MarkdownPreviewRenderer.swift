import Foundation

enum MarkdownPreviewRenderer {
    static func renderHTML(from markdown: String) -> String {
        let body = renderBlocks(from: markdown)

        return """
        <!doctype html>
        <html>
        <head>
        <meta charset="utf-8">
        <style>
        :root {
            color-scheme: light;
            --text: #1f2328;
            --muted: #59636e;
            --border: #d8dee4;
            --soft: #f6f8fa;
            --soft-2: #eef2f6;
            --accent: #0969da;
        }
        html, body {
            margin: 0;
            padding: 0;
            background: transparent;
        }
        body {
            font-family: -apple-system, BlinkMacSystemFont, sans-serif;
            font-size: 14px;
            line-height: 1.62;
            color: var(--text);
            padding: 14px 16px;
            background: #fff;
        }
        h1, h2, h3, h4, h5, h6 {
            margin: 1.05em 0 0.45em 0;
            line-height: 1.3;
            font-weight: 680;
            letter-spacing: -0.01em;
        }
        h1 {
            font-size: 1.48em;
            padding-bottom: 0.28em;
            border-bottom: 1px solid var(--border);
        }
        h2 {
            font-size: 1.28em;
            padding-bottom: 0.2em;
            border-bottom: 1px solid var(--border);
        }
        h3 { font-size: 1.12em; }
        p {
            margin: 0 0 0.9em 0;
        }
        ul, ol {
            margin: 0 0 0.95em 1.35em;
            padding: 0;
        }
        li {
            margin: 0.2em 0;
            padding-left: 0.1em;
        }
        blockquote {
            margin: 0 0 0.9em 0;
            padding: 0.1em 0 0.1em 0.9em;
            color: var(--muted);
            border-left: 3px solid #c7d2e0;
        }
        pre {
            margin: 0 0 0.95em 0;
            padding: 11px 12px;
            border-radius: 8px;
            background: var(--soft);
            overflow-x: auto;
            white-space: pre-wrap;
            border: 1px solid var(--border);
        }
        code {
            font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
            font-size: 0.92em;
        }
        p code, li code, blockquote code {
            padding: 0.1em 0.34em;
            background: var(--soft);
            border-radius: 5px;
        }
        table {
            border-collapse: collapse;
            width: 100%;
            margin: 0 0 0.95em 0;
            border: 1px solid var(--border);
            border-radius: 8px;
            overflow: hidden;
        }
        th, td {
            border: 1px solid var(--border);
            padding: 7px 9px;
            text-align: left;
            vertical-align: top;
        }
        th {
            background: var(--soft-2);
            font-weight: 600;
        }
        hr {
            border: none;
            border-top: 1px solid var(--border);
            margin: 1.2em 0;
        }
        a {
            color: var(--accent);
            text-decoration: none;
        }
        strong {
            font-weight: 700;
        }
        em {
            font-style: italic;
        }
        </style>
        </head>
        <body>\(body)</body>
        </html>
        """
    }

    private static func renderBlocks(from markdown: String) -> String {
        let lines = markdown.components(separatedBy: .newlines)
        var htmlBlocks: [String] = []
        var index = 0

        while index < lines.count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty {
                index += 1
                continue
            }

            if trimmed == "```" {
                htmlBlocks.append(renderCodeBlock(lines: lines, index: &index))
                continue
            }

            if let headingHTML = renderHeadingIfPossible(trimmed) {
                htmlBlocks.append(headingHTML)
                index += 1
                continue
            }

            if let tableHTML = renderTableIfPossible(lines: lines, index: &index) {
                htmlBlocks.append(tableHTML)
                continue
            }

            if let listHTML = renderListIfPossible(lines: lines, index: &index) {
                htmlBlocks.append(listHTML)
                continue
            }

            if let blockquoteHTML = renderBlockquoteIfPossible(lines: lines, index: &index) {
                htmlBlocks.append(blockquoteHTML)
                continue
            }

            if isHorizontalRule(trimmed) {
                htmlBlocks.append("<hr>")
                index += 1
                continue
            }

            htmlBlocks.append(renderParagraph(lines: lines, index: &index))
        }

        return htmlBlocks.joined()
    }

    private static func renderCodeBlock(lines: [String], index: inout Int) -> String {
        var codeLines: [String] = []
        index += 1
        while index < lines.count, lines[index].trimmingCharacters(in: .whitespaces) != "```" {
            codeLines.append(lines[index])
            index += 1
        }
        if index < lines.count { index += 1 }
        return "<pre><code>\(escapeHTML(codeLines.joined(separator: "\n")))</code></pre>"
    }

    private static func renderHeadingIfPossible(_ line: String) -> String? {
        let level = line.prefix { $0 == "#" }.count
        guard (1...6).contains(level) else { return nil }
        let content = line.dropFirst(level).trimmingCharacters(in: .whitespaces)
        guard !content.isEmpty else { return nil }
        return "<h\(level)>\(renderInlineMarkdown(content))</h\(level)>"
    }

    private static func renderListIfPossible(lines: [String], index: inout Int) -> String? {
        guard listLine(from: lines[index]) != nil else { return nil }

        var listLines: [ListLine] = []
        while index < lines.count, let line = listLine(from: lines[index]) {
            listLines.append(line)
            index += 1
        }

        var segments: [(ListKind, [ListLine])] = []
        for line in listLines {
            if var last = segments.last, last.0 == line.kind {
                last.1.append(line)
                segments[segments.count - 1] = last
            } else {
                segments.append((line.kind, [line]))
            }
        }

        var html = ""
        for (kind, segment) in segments {
            let tag = kind == .ordered ? "ol" : "ul"
            html += "<\(tag)>"
            for item in segment {
                let indentStyle = item.indentLevel > 0 ? " style=\"margin-left: \(Double(item.indentLevel) * 1.15)em\"" : ""
                html += "<li\(indentStyle)>\(renderInlineMarkdown(item.content))</li>"
            }
            html += "</\(tag)>"
        }
        return html
    }

    private static func renderBlockquoteIfPossible(lines: [String], index: inout Int) -> String? {
        let trimmed = lines[index].trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix(">") else { return nil }

        var quoteLines: [String] = []
        while index < lines.count {
            let current = lines[index].trimmingCharacters(in: .whitespaces)
            guard current.hasPrefix(">") else { break }
            quoteLines.append(current.dropFirst().trimmingCharacters(in: .whitespaces))
            index += 1
        }
        return "<blockquote>\(renderInlineMarkdown(quoteLines.joined(separator: " ")))</blockquote>"
    }

    private static func renderParagraph(lines: [String], index: inout Int) -> String {
        var paragraphLines = [lines[index].trimmingCharacters(in: .whitespaces)]
        index += 1

        while index < lines.count {
            let trimmed = lines[index].trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty ||
                trimmed == "```" ||
                renderHeadingIfPossible(trimmed) != nil ||
                renderTableIfPossible(lines: lines, index: &index, dryRun: true) != nil ||
                listLine(from: lines[index]) != nil ||
                trimmed.hasPrefix(">") ||
                isHorizontalRule(trimmed) {
                break
            }
            paragraphLines.append(trimmed)
            index += 1
        }
        return "<p>\(renderInlineMarkdown(paragraphLines.joined(separator: " ")))</p>"
    }

    private static func renderTableIfPossible(lines: [String], index: inout Int, dryRun: Bool = false) -> String? {
        guard index + 1 < lines.count else { return nil }
        let header = lines[index]
        let separator = lines[index + 1]
        guard isPipeRow(header), isSeparatorRow(separator) else { return nil }

        var rowIndex = index + 2
        var rows: [[String]] = []
        while rowIndex < lines.count, isPipeRow(lines[rowIndex]) {
            rows.append(parsePipeRow(lines[rowIndex]))
            rowIndex += 1
        }

        if dryRun { return "" }

        let headers = parsePipeRow(header)
        var html = "<table><thead><tr>"
        for item in headers {
            html += "<th>\(renderInlineMarkdown(item))</th>"
        }
        html += "</tr></thead><tbody>"

        for row in rows {
            html += "<tr>"
            for item in row {
                html += "<td>\(renderInlineMarkdown(item))</td>"
            }
            html += "</tr>"
        }
        html += "</tbody></table>"
        index = rowIndex
        return html
    }

    private static func listLine(from line: String) -> ListLine? {
        let leadingSpaces = line.prefix { $0 == " " }.count
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard let kind = listKind(for: trimmed) else { return nil }
        return ListLine(
            kind: kind,
            indentLevel: max(0, leadingSpaces / 2),
            content: listItemContent(from: trimmed, kind: kind)
        )
    }

    private static func isPipeRow(_ line: String) -> Bool {
        line.contains("|") && !parsePipeRow(line).isEmpty
    }

    private static func isSeparatorRow(_ line: String) -> Bool {
        let cells = parsePipeRow(line)
        guard !cells.isEmpty else { return false }
        return cells.allSatisfy { cell in
            let trimmed = cell.replacingOccurrences(of: ":", with: "").trimmingCharacters(in: .whitespaces)
            return !trimmed.isEmpty && trimmed.allSatisfy { $0 == "-" }
        }
    }

    private static func parsePipeRow(_ line: String) -> [String] {
        line
            .split(separator: "|", omittingEmptySubsequences: false)
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .drop(while: { $0.isEmpty })
            .reversed()
            .drop(while: { $0.isEmpty })
            .reversed()
    }

    private static func isHorizontalRule(_ line: String) -> Bool {
        let trimmed = line.replacingOccurrences(of: " ", with: "")
        return trimmed == "---" || trimmed == "***"
    }

    private static func listKind(for line: String) -> ListKind? {
        if line.hasPrefix("- ") || line.hasPrefix("* ") || line.hasPrefix("+ ") {
            return .unordered
        }

        let parts = line.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2, Int(parts[0]) != nil, parts[1].hasPrefix(" ") else {
            return nil
        }
        return .ordered
    }

    private static func listItemContent(from line: String, kind: ListKind) -> String {
        switch kind {
        case .unordered:
            return String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
        case .ordered:
            let parts = line.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2 else { return line }
            return String(parts[1]).trimmingCharacters(in: .whitespaces)
        }
    }

    private static func renderInlineMarkdown(_ text: String) -> String {
        var html = escapeHTML(text)

        let codeSpans = captureMatches(pattern: #"`([^`]+)`"#, in: html)
        for (idx, match) in codeSpans.enumerated() {
            let token = "%%CODE\(idx)%%"
            html = html.replacingOccurrences(of: match.full, with: token)
        }

        html = replacingRegex(pattern: #"\[([^\]]+)\]\((https?://[^\s\)]+)\)"#, in: html) { result in
            let label = result[1]
            let url = result[2]
            return "<a href=\"\(url)\">\(label)</a>"
        }

        html = replacingRegex(pattern: #"\*\*([^*]+)\*\*"#, in: html) { result in
            "<strong>\(result[1])</strong>"
        }
        html = replacingRegex(pattern: #"__([^_]+)__"#, in: html) { result in
            "<strong>\(result[1])</strong>"
        }
        html = replacingRegex(pattern: #"(?<!\*)\*([^*]+)\*(?!\*)"#, in: html) { result in
            "<em>\(result[1])</em>"
        }
        html = replacingRegex(pattern: #"(?<!_)_([^_]+)_(?!_)"#, in: html) { result in
            "<em>\(result[1])</em>"
        }

        for (idx, match) in codeSpans.enumerated() {
            let token = "%%CODE\(idx)%%"
            let replacement = "<code>\(match.groups[0])</code>"
            html = html.replacingOccurrences(of: token, with: replacement)
        }

        return html
    }

    private static func captureMatches(pattern: String, in text: String) -> [RegexCapture] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return []
        }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: nsRange).compactMap { match in
            guard match.numberOfRanges >= 2,
                  let fullRange = Range(match.range(at: 0), in: text) else { return nil }

            var groups: [String] = []
            for groupIdx in 1..<match.numberOfRanges {
                guard let groupRange = Range(match.range(at: groupIdx), in: text) else {
                    groups.append("")
                    continue
                }
                groups.append(String(text[groupRange]))
            }
            return RegexCapture(full: String(text[fullRange]), groups: groups)
        }
    }

    private static func replacingRegex(pattern: String, in text: String, _ transform: (RegexResult) -> String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return text
        }

        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = regex.matches(in: text, range: nsRange)
        guard !matches.isEmpty else { return text }

        var output = text
        for match in matches.reversed() {
            guard let fullRange = Range(match.range(at: 0), in: output) else { continue }
            var groups: [String] = []
            for idx in 1..<match.numberOfRanges {
                guard let groupRange = Range(match.range(at: idx), in: output) else {
                    groups.append("")
                    continue
                }
                groups.append(String(output[groupRange]))
            }
            output.replaceSubrange(fullRange, with: transform(RegexResult(groups: groups)))
        }
        return output
    }

    private static func escapeHTML(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}

private struct RegexCapture {
    let full: String
    let groups: [String]
}

private struct RegexResult {
    let groups: [String]

    subscript(index: Int) -> String {
        guard groups.indices.contains(index - 1) else { return "" }
        return groups[index - 1]
    }
}

private struct ListLine {
    let kind: ListKind
    let indentLevel: Int
    let content: String
}

private enum ListKind: String {
    case unordered
    case ordered
}
