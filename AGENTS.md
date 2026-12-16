# Agents

Everything a coding agent working in this repository needs to know is in
[CLAUDE.md](CLAUDE.md): the commands, the structure, how to add a tab and a
setting, the tests, the phase gate, the pitfalls. Read it before changing
anything.

In short, the rules that are not up for negotiation:

- The built app is at most 10 MB (`make gates`).
- Public macOS APIs only; no private frameworks and no `defaults write`.
- No administrator rights, no `sudo`, no privileged helper.
- Every file write goes through `FileGate`; processes are started only through
  `Sources/ConduKit/System/Run.swift`.
- No Dock feature is built.
- The target is macOS 11.0, arm64 only; newer APIs are guarded with
  `#available`.
- No `async/await`, no SwiftUI and no third-party dependencies.
- Every feature comes with unit, drawing and end-to-end tests: `make test`,
  `make e2e`.
- Commits are local, in English and in the imperative; nothing is pushed.
- The README and the pages at the top of the repository are in English; the
  internal design notes under `docs/` are in Turkish (CLAUDE.md lists which is
  which). Only what really works is described as working.
