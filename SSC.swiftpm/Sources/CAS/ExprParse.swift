import Foundation

// MARK: - Tokenizer

enum Token: Equatable {
    case number(String)
    case identifier(String)
    case op(Character)
    case lparen
    case rparen
    case eof
}

struct Tokenizer {
    let input: [Character]
    var pos: Int = 0

    init(_ s: String) {
        self.input = Array(s)
    }

    mutating func peek() -> Token {
        let saved = pos
        let tok = next()
        pos = saved
        return tok
    }

    mutating func next() -> Token {
        skipWhitespace()
        guard pos < input.count else { return .eof }

        let ch = input[pos]

        if ch == "(" { pos += 1; return .lparen }
        if ch == ")" { pos += 1; return .rparen }
        if ch == "+" || ch == "-" || ch == "*" || ch == "/" || ch == "^" {
            pos += 1
            return .op(ch)
        }
        
        // Handle '×' (multiplication symbol) as multiply operator
        if ch == "×" {
            pos += 1
            return .op("*")
        }
        // Handle '·' (middle dot) as multiply operator  
        if ch == "·" {
            pos += 1
            return .op("*")
        }

        // Number: digits, optional dot and more digits
        if ch.isNumber || ch == "." {
            var num = ""
            while pos < input.count && (input[pos].isNumber || input[pos] == ".") {
                num.append(input[pos])
                pos += 1
            }
            return .number(num)
        }

        // Identifier: letter or underscore, then alphanumeric/underscore
        if ch.isLetter || ch == "_" {
            var ident = ""
            while pos < input.count && (input[pos].isLetter || input[pos].isNumber || input[pos] == "_") {
                ident.append(input[pos])
                pos += 1
            }
            
            // Known multi-letter identifiers that should NOT be split
            let knownMultiLetter = ["sqrt", "exp", "sin", "cos", "tan", "log", "ln", "gcd"]
            
            // If it's a known function/constant or contains digits/underscores, return as-is
            if knownMultiLetter.contains(ident.lowercased()) || 
               ident.contains("_") || 
               ident.contains(where: { $0.isNumber }) {
                return .identifier(ident)
            }
            
            // For pure letter sequences like "aj", "xyz", split into single letters
            // Return first letter now, rewind position to allow subsequent letters to be parsed
            if ident.count > 1 {
                // Rewind to just after first character
                pos = pos - ident.count + 1
                return .identifier(String(ident.first!))
            }
            
            return .identifier(ident)
        }

        // Unknown character - skip
        pos += 1
        return next()
    }

    private mutating func skipWhitespace() {
        while pos < input.count && input[pos].isWhitespace {
            pos += 1
        }
    }
}

// MARK: - Parser

public enum ParseError: Error, LocalizedError {
    case unexpectedToken(String)
    case unexpectedEnd
    case unknownFunction(String)

    public var errorDescription: String? {
        switch self {
        case .unexpectedToken(let t): return "Unexpected token: \(t)"
        case .unexpectedEnd: return "Unexpected end of expression"
        case .unknownFunction(let f): return "Unknown function: \(f)"
        }
    }
}

extension Expr {
    /// Parse a string into an Expr.
    public static func parse(_ s: String) throws -> Expr {
        var parser = ExprParser(s)
        let result = try parser.parseExpression()
        return result
    }
}

struct ExprParser {
    var tokenizer: Tokenizer

    init(_ s: String) {
        tokenizer = Tokenizer(s)
    }

    // expression = term (('+' | '-') term)*
    mutating func parseExpression() throws -> Expr {
        var result = try parseTerm()

        while true {
            let tok = tokenizer.peek()
            switch tok {
            case .op("+"):
                _ = tokenizer.next()
                let rhs = try parseTerm()
                result = Expr.makeAdd(result, rhs)
            case .op("-"):
                _ = tokenizer.next()
                let rhs = try parseTerm()
                result = Expr.makeSub(result, rhs)
            default:
                return result
            }
        }
    }

    // term = unary (('*' | '/' | implicit_mul) unary)*
    mutating func parseTerm() throws -> Expr {
        var result = try parseUnary()

        while true {
            let tok = tokenizer.peek()
            switch tok {
            case .op("*"):
                _ = tokenizer.next()
                let rhs = try parseUnary()
                result = Expr.makeMul(result, rhs)
            case .op("/"):
                _ = tokenizer.next()
                let rhs = try parseUnary()
                result = Expr.makeDiv(result, rhs)
            case .number, .identifier, .lparen:
                // Implicit multiplication: 2x, 2(x+1), x(y+1)
                let rhs = try parseUnary()
                result = Expr.makeMul(result, rhs)
            default:
                return result
            }
        }
    }

    // unary = '-' unary | power
    mutating func parseUnary() throws -> Expr {
        let tok = tokenizer.peek()
        if case .op("-") = tok {
            _ = tokenizer.next()
            let expr = try parseUnary()
            return Expr.makeNeg(expr)
        }
        return try parsePower()
    }

    // power = primary ('^' unary)?    -- right-associative
    mutating func parsePower() throws -> Expr {
        let base = try parsePrimary()

        let tok = tokenizer.peek()
        if case .op("^") = tok {
            _ = tokenizer.next()
            let exponent = try parseUnary()  // right-associative via parseUnary
            return Expr.makePow(base, exponent)
        }
        return base
    }

    // primary = NUMBER | IDENT '(' expr ')' | IDENT | '(' expr ')'
    mutating func parsePrimary() throws -> Expr {
        let tok = tokenizer.next()

        switch tok {
        case .number(let s):
            if s.contains(".") {
                guard let d = Double(s) else {
                    throw ParseError.unexpectedToken(s)
                }
                return .double(d)
            }
            guard let n = Int(s) else {
                throw ParseError.unexpectedToken(s)
            }
            return .integer(n)

        case .identifier(let name):
            // Check for constants
            if name == "pi" {
                return .constant(.pi)
            }
            if name == "e" {
                return .constant(.e)
            }

            // Check for known function calls only
            // Unknown identifiers followed by ( are treated as implicit multiplication
            // e.g., n(n+1) means n * (n+1), not function call n(...)
            let knownFunctions = ["sqrt", "exp"]
            if knownFunctions.contains(name), tokenizer.peek() == .lparen {
                _ = tokenizer.next() // consume '('
                let arg = try parseExpression()
                let closeTok = tokenizer.next()
                guard closeTok == .rparen else {
                    throw ParseError.unexpectedToken("expected ')'")
                }

                switch name {
                case "sqrt": return Expr.makeFn(.sqrt, arg)
                case "exp": return Expr.makeFn(.exp, arg)
                default: return .symbol(name) // Should not reach here
                }
            }

            // Return as symbol - implicit multiplication handled by parseTerm
            return .symbol(name)

        case .lparen:
            let expr = try parseExpression()
            let closeTok = tokenizer.next()
            guard closeTok == .rparen else {
                throw ParseError.unexpectedToken("expected ')'")
            }
            return expr

        case .eof:
            throw ParseError.unexpectedEnd

        case .op(let c):
            throw ParseError.unexpectedToken(String(c))

        case .rparen:
            throw ParseError.unexpectedToken(")")
        }
    }
}
