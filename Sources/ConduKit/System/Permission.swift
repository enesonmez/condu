// Where one of macOS' permissions stands, found out without macOS asking the
// user anything. Condu doesn't remember a permission itself: macOS may take
// one back (the user did, or Condu was rebuilt or updated), and what Condu
// remembered would then bring up the question out of nowhere.

public enum Permission: String {
    case allowed
    /// Nobody has answered yet: using the thing now would bring up macOS' question.
    case unasked
    case refused
    /// It can't be told just now (the other app isn't running).
    case unknown
}
