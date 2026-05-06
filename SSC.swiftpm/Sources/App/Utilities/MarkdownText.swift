import SwiftUI

// MARK: - Markdown Text Renderer
// Renders text with markdown formatting + custom equation syntax:
//   **bold**          → bold
//   *italic*          → italic
//   `code`            → monospaced
//   $equation$        → math-style (italic, serif-ish, accent color)
//
// Use `MarkdownText("Show $a + b = 2k$ is *even*.")` anywhere a styled Text is needed.

struct MarkdownText: View {
    let raw: String
    var equationColor: Color
    var equationFont: Font?
    var textColor: Color?

    /// Classic ink blue — formal dark blue used for math.
    static let inkBlue = Color(red: 0.10, green: 0.20, blue: 0.45)

    init(_ raw: String, equationColor: Color = MarkdownText.inkBlue, equationFont: Font? = nil, textColor: Color? = nil) {
        self.raw = raw
        self.equationColor = equationColor
        self.equationFont = equationFont
        self.textColor = textColor
    }
    
    var body: some View {
        Text(attributed)
    }
    
    /// Build a single AttributedString by concatenating styled fragments.
    /// We pre-process `$...$` segments because AttributedString's built-in
    /// markdown parser doesn't understand them.
    private var attributed: AttributedString {
        var result = AttributedString()
        
        for segment in segments(in: raw) {
            switch segment {
            case .markdown(let str):
                var attr: AttributedString
                if let parsed = try? AttributedString(
                    markdown: str,
                    options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
                ) {
                    attr = parsed
                } else {
                    attr = AttributedString(str)
                }
                if let textColor {
                    attr.foregroundColor = textColor
                }
                result.append(attr)
            case .equation(let str):
                var eq = AttributedString(str)
                eq.foregroundColor = equationColor
                eq.font = equationFont ?? .body.italic()
                result.append(eq)
            }
        }
        return result
    }
    
    // MARK: - Segment Parsing
    
    private enum Segment {
        case markdown(String)
        case equation(String)
    }
    
    /// Split string into alternating markdown / equation segments.
    /// Handles escaped `\$` as literal dollar signs.
    private func segments(in input: String) -> [Segment] {
        var segments: [Segment] = []
        var buffer = ""
        var insideEquation = false
        var i = input.startIndex
        
        while i < input.endIndex {
            let ch = input[i]
            
            // Handle escape: \$ → literal $
            if ch == "\\", input.index(after: i) < input.endIndex, input[input.index(after: i)] == "$" {
                buffer.append("$")
                i = input.index(i, offsetBy: 2)
                continue
            }
            
            if ch == "$" {
                if insideEquation {
                    segments.append(.equation(buffer))
                    buffer.removeAll()
                    insideEquation = false
                } else {
                    if !buffer.isEmpty {
                        segments.append(.markdown(buffer))
                        buffer.removeAll()
                    }
                    insideEquation = true
                }
            } else {
                buffer.append(ch)
            }
            i = input.index(after: i)
        }
        
        // Flush remainder (treat unclosed equation as plain markdown)
        if !buffer.isEmpty {
            if insideEquation {
                segments.append(.markdown("$" + buffer))
            } else {
                segments.append(.markdown(buffer))
            }
        }
        return segments
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 12) {
        MarkdownText("This is **bold** and *italic*. Here's an equation: $a + b = 2(j + k)$ that's even.")
        MarkdownText("Use a `code` snippet, or **emphasize** something important.")
        MarkdownText("Witnesses: $n = 2k$ where *k* is any integer.")
    }
    .padding()
}
