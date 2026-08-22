import Foundation

/// The command line, read by name.
///
/// Every read removes what it read, so what is left over is a word nobody understood: a misspelled
/// flag must not be silently ignored.
struct Arguments {
    private var words: [String]

    init(_ words: some Sequence<String>) {
        self.words = Array(words)
    }

    /// The next word that is neither a flag nor a flag's value.
    ///
    /// Every flag takes a value, so the word after one is its value, whatever order they were
    /// typed.
    mutating func next() -> String? {
        let index = words.indices.first {
            !words[$0].hasPrefix("--") && ($0 == 0 || !words[$0 - 1].hasPrefix("--"))
        }
        guard let index else { return nil }
        return words.remove(at: index)
    }

    /// Whether `--name` is there, for a flag that takes no value.
    ///
    /// Read before any positional: `next()` takes the word after a flag as that flag's value.
    mutating func flag(_ name: String) -> Bool {
        guard let index = words.firstIndex(of: "--\(name)") else { return false }
        words.remove(at: index)
        return true
    }

    /// The value after `--name`, or nil when absent. Exits when the flag is last, which is a typo.
    mutating func value(of name: String) -> String? {
        guard let index = words.firstIndex(of: "--\(name)") else { return nil }
        guard index + 1 < words.count, !words[index + 1].hasPrefix("--") else {
            fail("--\(name) needs a value")
        }
        let value = words[index + 1]
        words.removeSubrange(index...(index + 1))
        return value
    }

    mutating func number(of name: String) -> Double? {
        guard let value = value(of: name) else { return nil }
        guard let number = Double(value) else { fail("--\(name) wants a number, not \(value)") }
        return number
    }

    mutating func integer(of name: String) -> Int? {
        guard let value = value(of: name) else { return nil }
        guard let number = Int(value) else { fail("--\(name) wants a whole number, not \(value)") }
        return number
    }

    var unread: [String] { words }
}

/// The words a flag takes, listed as a person reads them: `stated, read-back or recalled`.
///
/// Built from the type the parse rejects against, so a message and the parse cannot come apart.
func words<Word: CaseIterable & RawRepresentable>(of: Word.Type) -> String
where Word.RawValue == String {
    let all = Word.allCases.map(\.rawValue)
    guard let last = all.last else { return "" }
    guard all.count > 1 else { return last }
    return all.dropLast().joined(separator: ", ") + " or " + last
}

/// Says what went wrong and stops: for a mistyped command, refusing beats guessing.
func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
    exit(1)
}
