import Foundation

/// Sanitizes strings to prevent text rendering attacks.
///
/// Inspired by Signal iOS's `StringSanitizer`:
/// - Limits grapheme clusters to prevent zalgo text (excessive combining characters)
/// - Prevents bidirectional text override attacks
/// - Validates URLs to prevent homograph attacks
public enum StringSanitizer {

    // MARK: - Constants

    /// Maximum Unicode scalars allowed in a single grapheme cluster.
    /// Signal uses 16 — beyond this is almost certainly an attack.
    public static let maxCodePointsPerGrapheme = 16

    /// Maximum total length for user-visible strings.
    public static let maxStringLength = 10_000

    // MARK: - Grapheme Cluster Validation

    /// Check if a character has an extremely long grapheme cluster.
    ///
    /// Zalgo text uses many combining characters stacked on a base character,
    /// which can cause layout issues or rendering hangs.
    public static func isExtremelyLongGraphemeCluster(_ character: Character) -> Bool {
        character.unicodeScalars.count > maxCodePointsPerGrapheme
    }

    /// Sanitize a string by replacing problematic grapheme clusters.
    ///
    /// - Parameters:
    ///   - input: The string to sanitize.
    ///   - maxLength: Maximum allowed string length.
    /// - Returns: Sanitized string with problematic clusters replaced by U+FFFD.
    public static func sanitize(_ input: String, maxLength: Int = maxStringLength) -> String {
        var result = ""
        result.reserveCapacity(min(input.count, maxLength))

        for character in input.prefix(maxLength) {
            if isExtremelyLongGraphemeCluster(character) {
                result.append("\u{FFFD}") // Replacement character
            } else {
                result.append(character)
            }
        }

        return result
    }

    // MARK: - Bidirectional Text Protection

    /// Characters that can be used for bidirectional text override attacks.
    /// These can make text appear in a different order than its logical order,
    /// used to spoof file extensions or URLs.
    private static let bidiControlCharacters: Set<Character> = [
        "\u{200B}", // Zero Width Space
        "\u{200C}", // Zero Width Non-Joiner
        "\u{200D}", // Zero Width Joiner
        "\u{200E}", // Left-to-Right Mark
        "\u{200F}", // Right-to-Left Mark
        "\u{202A}", // Left-to-Right Embedding
        "\u{202B}", // Right-to-Left Embedding
        "\u{202C}", // Pop Directional Formatting
        "\u{202D}", // Left-to-Right Override
        "\u{202E}", // Right-to-Left Override
        "\u{2066}", // Left-to-Right Isolate
        "\u{2067}", // Right-to-Left Isolate
        "\u{2068}", // First Strong Isolate
        "\u{2069}", // Pop Directional Isolate
    ]

    /// Check if a string contains bidirectional control characters.
    public static func containsBidiControls(_ string: String) -> Bool {
        string.contains(where: { bidiControlCharacters.contains($0) })
    }

    /// Remove bidirectional control characters from a string.
    public static func stripBidiControls(_ string: String) -> String {
        string.filter { !bidiControlCharacters.contains($0) }
    }

    // MARK: - URL Validation

    /// Validate a URL string for safety.
    ///
    /// Signal pattern:
    /// - Requires HTTPS
    /// - Disallows username/password in URLs
    /// - Rejects mixed ASCII/non-ASCII hostnames (anti-homograph)
    /// - Blocks suspicious TLDs
    public static func isSafeURL(_ urlString: String) -> Bool {
        guard let url = URL(string: urlString) else { return false }

        // Must be HTTPS
        guard url.scheme?.lowercased() == "https" else { return false }

        // No username or password in URL
        guard url.user == nil && url.password == nil else { return false }

        guard let host = url.host?.lowercased() else { return false }

        // Block suspicious TLDs
        let blockedTLDs = ["onion", "localhost", "test", "invalid", "example"]
        let tld = host.components(separatedBy: ".").last ?? ""
        guard !blockedTLDs.contains(tld) else { return false }

        // Check for mixed-script homograph attacks
        guard !hasMixedScriptHost(host) else { return false }

        return true
    }

    /// Check if a hostname uses mixed scripts (potential homograph attack).
    ///
    /// Simple heuristic: check if the host contains non-ASCII characters
    /// alongside ASCII letters, which may indicate a homograph attack.
    private static func hasMixedScriptHost(_ host: String) -> Bool {
        let hasASCII = host.contains(where: { $0.isASCII && $0.isLetter })
        let hasNonASCII = host.contains(where: { !$0.isASCII && !$0.isWhitespace && $0 != "." && $0 != "-" })
        return hasASCII && hasNonASCII
    }

    // MARK: - Weak PIN Detection

    /// Check if a PIN is too weak.
    ///
    /// Signal pattern: Reject all-identical-digit PINs and sequences.
    public static func isWeakPIN(_ pin: String) -> Bool {
        guard pin.count >= 4 else { return true }

        // All identical digits
        let first = pin.first!
        if pin.allSatisfy({ $0 == first }) { return true }

        // Sequential (ascending or descending)
        let digits = pin.compactMap { $0.wholeNumberValue }
        guard digits.count == pin.count else { return true }

        var ascending = true
        var descending = true
        for i in 1..<digits.count {
            if digits[i] != digits[i-1] + 1 { ascending = false }
            if digits[i] != digits[i-1] - 1 { descending = false }
        }

        return ascending || descending
    }
}
