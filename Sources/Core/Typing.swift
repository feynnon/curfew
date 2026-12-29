import Foundation

/// What one key does to the word being typed.
public enum Stroke: Equatable { case letter(String), finished, nothing, wrong }

/// A word is finished with its last letter, so the words are typed in one go. Space and Return
/// between them are allowed and do nothing.
public func stroke(_ ch: Character, typed: String, word: String) -> Stroke {
    if ch.isWhitespace || ch == "\u{3}" { return typed.isEmpty ? .nothing : .wrong } // \u{3} is Enter on the number pad
    let next = typed + String(ch)
    guard word.lowercased().hasPrefix(next.lowercased()) else { return .wrong }
    return next.count == word.count ? .finished : .letter(next)
}
