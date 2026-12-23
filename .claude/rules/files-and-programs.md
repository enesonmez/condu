---
paths:
  - "Sources/ConduCore/{FileGate,Kept,ToolsLogic,ConvertRules}.swift"
  - "Sources/ConduKit/System/{Run,Capture,Picker,Convert,ConvertPictures,ConvertDocuments,ConvertOffice,Updater}.swift"
  - "Sources/ConduKit/Panels/{ToolsPanel,ToolsJobs}.swift"
---

# Writing files, starting programs, the Tools tab

What the gate accepts and refuses, how a result is handed over and how a
program is started are described in [SECURITY.md](../../SECURITY.md): "Layer 1",
"Starting a program", "Screenshots" and "The converter". Here is what to do in
the code.

- **A result for the user goes through the gate in two steps.** Make it in
  `gate.workFolder()` (whoever asked for it removes it) and hand it over only
  with `gate.deliver(_:to:base:ext:create:)`, which never writes over anything.
  Do not check for a free name yourself: between the check and the move another
  program could take it.
- A framework that is given a place to write (`AVAssetWriter`,
  `CGImageDestinationCreateWithURL`, `.outputURL =`) is used only in
  `Convert.swift`, always into a work folder. Low-level file calls
  (`renamex_np`, `copyfile`, `mkdir`…) are used only in `FileGate.swift`.
- A quit in the middle of a job leaves a work folder: `sweepWork()` removes the
  ones older than a day when the Tools tab starts.
- **The programs** are `screencapture`, LibreOffice's `soffice` and `ditto`, the
  last only to unpack an update whose signature and hash were checked
  (`Updater.fetchAndPut`). **A new one** is a new case of `RunTool`, in
  `Run.swift`, and a decision (an ADR); a caller names a case, never a path. Arguments are a list, never a command line. Call a runner
  only in `work.run`: it waits, and refuses the main thread. Arguments are
  never logged: they hold the user's file names.
- **Condu's own app** is written only in `Updater.put`, between
  `gate.grantOwnBundle(bundle)` and `gate.grantOwnBundle(nil)`. What has to hold
  before that is in [SECURITY.md](../../SECURITY.md#updates); a new step keeps
  the order: check, copy beside, check again, swap.
- The text an update's signature is made over is said twice: `UpdateFeed.signed`
  and `scripts/sign-update.sh`. Change both; `UpdaterTests` fails otherwise.
- **No call that returns the screen's pixels** is made anywhere; macOS'
  `screencapture` takes the picture. Where Screen Recording stands is looked up
  before each picture (`CGPreflightScreenCaptureAccess`); macOS' question
  (`CGRequestScreenCaptureAccess`) comes only from the user's click on a
  screenshot button or their key. The rules for permissions in
  `.claude/rules/macos-and-internet.md` hold here too.
- The island leaves the screen (`host.hide(true)`; closing it would leave the
  closed one in the picture) and the tool starts 0.4 s later. However it ends,
  `host.hide(false)` brings it back.
- With `--data-dir` the screenshots folder defaults to
  `<data dir>/screenshots`, so a test's Condu never writes into the user's
  Pictures.
- What can't be converted, and why, is in
  [ANALIZ.md](../../docs/ANALIZ.md) (in Turkish). HTML and web archives stay
  unread: their reader could load things from the internet.
