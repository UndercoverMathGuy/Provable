import Foundation

public enum ModularArithmetic {
    // MARK: - Basic Number Theory

    /// Greatest common divisor using Euclidean algorithm.
    public static func gcd(_ a: Int, _ b: Int) -> Int {
        var a = Swift.abs(a), b = Swift.abs(b)
        while b != 0 {
            let t = b
            b = a % b
            a = t
        }
        return a
    }

    /// Least common multiple.
    public static func lcm(_ a: Int, _ b: Int) -> Int {
        if a == 0 || b == 0 { return 0 }
        return Swift.abs(a / gcd(a, b) * b)
    }

    /// Extended Euclidean algorithm.
    /// Returns (gcd, x, y) such that a*x + b*y = gcd(a, b).
    public static func extendedGCD(_ a: Int, _ b: Int) -> (gcd: Int, x: Int, y: Int) {
        if b == 0 {
            return (a, 1, 0)
        }
        let (g, x1, y1) = extendedGCD(b, a % b)
        return (g, y1, x1 - (a / b) * y1)
    }

    // MARK: - Modular Arithmetic

    /// Overflow-safe modular multiplication using Russian peasant method.
    public static func mulmod(_ a: Int, _ b: Int, _ m: Int) -> Int {
        precondition(m > 0, "Modulus must be positive")
        var a = a % m
        if a < 0 { a += m }
        var b = b % m
        if b < 0 { b += m }

        // For values that won't overflow, use direct multiplication
        if a < Int(Int32.max) && b < Int(Int32.max) {
            return (a * b) % m
        }

        // Russian peasant multiplication for large values
        var result = 0
        var base = a
        var exp = b
        while exp > 0 {
            if exp % 2 == 1 {
                result = (result + base) % m
            }
            base = (base + base) % m
            exp /= 2
        }
        return result
    }

    /// Modular exponentiation using binary exponentiation.
    /// Computes (base^exp) mod m.
    public static func modPow(_ base: Int, _ exp: Int, _ mod: Int) -> Int {
        precondition(mod > 0, "Modulus must be positive")
        if mod == 1 { return 0 }

        var result = 1
        var base = base % mod
        if base < 0 { base += mod }
        var exp = exp

        // Handle negative exponents via modular inverse
        if exp < 0 {
            guard let inv = modInverse(base, mod) else {
                fatalError("Cannot compute negative exponent: base has no modular inverse")
            }
            base = inv
            exp = -exp
        }

        while exp > 0 {
            if exp % 2 == 1 {
                result = mulmod(result, base, mod)
            }
            exp /= 2
            base = mulmod(base, base, mod)
        }
        return result
    }

    /// Modular inverse of a mod m.
    /// Returns x such that (a * x) mod m == 1, or nil if gcd(a, m) != 1.
    public static func modInverse(_ a: Int, _ m: Int) -> Int? {
        let (g, x, _) = extendedGCD(a, m)
        if g != 1 { return nil }
        var result = x % m
        if result < 0 { result += m }
        return result
    }

    /// Modular addition: (a + b) mod m.
    public static func modAdd(_ a: Int, _ b: Int, _ m: Int) -> Int {
        var result = (a % m + b % m) % m
        if result < 0 { result += m }
        return result
    }

    /// Modular subtraction: (a - b) mod m.
    public static func modSub(_ a: Int, _ b: Int, _ m: Int) -> Int {
        var result = (a % m - b % m) % m
        if result < 0 { result += m }
        return result
    }

    /// Modular multiplication: (a * b) mod m.
    public static func modMul(_ a: Int, _ b: Int, _ m: Int) -> Int {
        mulmod(a, b, m)
    }

    // MARK: - Primality

    /// Trial division primality test.
    public static func isPrime(_ n: Int) -> Bool {
        if n < 2 { return false }
        if n < 4 { return true }
        if n % 2 == 0 || n % 3 == 0 { return false }
        var i = 5
        while i * i <= n {
            if n % i == 0 || n % (i + 2) == 0 { return false }
            i += 6
        }
        return true
    }

    /// Euler's totient function: count of integers up to n that are coprime with n.
    public static func eulerTotient(_ n: Int) -> Int {
        if n <= 0 { return 0 }
        if n == 1 { return 1 }
        var result = n
        var num = n
        var p = 2
        while p * p <= num {
            if num % p == 0 {
                while num % p == 0 {
                    num /= p
                }
                result -= result / p
            }
            p += 1
        }
        if num > 1 {
            result -= result / num
        }
        return result
    }
}
