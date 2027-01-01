---
paths:
  - "Sources/ConduCore/{FileGate,Kept,ToolsLogic,ConvertRules}.swift"
  - "Sources/ConduKit/System/{Run,Capture,Picker,Convert,ConvertPictures,ConvertDocuments,ConvertOffice,Updater}.swift"
  - "Sources/ConduKit/Panels/{ToolsPanel,ToolsJobs}.swift"
---

# Writing files, starting programs, the Tools tab

What the gate accepts and refuses, how a result is handed over and how a
program is started, and why, is in SECURITY.md:
[Layer 1](../../SECURITY.md#layer-1-filegate-the-only-way-to-write),
[Starting a program](../../SECURITY.md#starting-a-program-runswift),
[Screenshots](../../SECURITY.md#screenshots) and
[The converter](../../SECURITY.md#the-converter). Here is what to do in the code.

- **A result for the user goes through the gate in two steps.** Make it in
  `gate.workFolder()`, hand it over only with
  `gate.deliver(_:to:base:ext:create:)`, and remove the work folder yourself.
  Do not check for a free name: `deliver` does, in one step with the move.
- A framework that is given a place to write (`AVAssetWriter`,
  `CGImageDestinationCreateWithURL`, `.outputURL =`) is used only in
  `Convert.swift`, always into a work folder. Low-level file calls
  (`renamex_np`, `copyfile`, `mkdir`…) are used only in `FileGate.swift`.
- **A new program** is a new case of `RunTool`, in `Run.swift`, and a decision
  (an ADR); a caller names a case, never a path. Call a runner only in
  `work.run`: it waits, and refuses the main thread. Never log the arguments:
  they hold the user's file names.
- **Condu's own app** is written only in `Updater.put`, between
  `gate.grantOwnBundle(bundle)` and `gate.grantOwnBundle(nil)`. What has to hold
  before that is in [SECURITY.md](../../SECURITY.md#updates); a new step keeps
  the order: check, copy beside, check again, swap.
- The text an update's signature is made over is said twice: `UpdateFeed.signed`
  and `scripts/sign-update.sh`. Change both; `UpdaterTests` fails otherwise.
- **Never call what returns the screen's pixels.** Look up where Screen Recording
  stands before each picture (`CGPreflightScreenCaptureAccess`); let macOS ask
  (`CGRequestScreenCaptureAccess`) only from the user's click on a screenshot
  button, their key, or "Allow…" in Settings. The rules for permissions in
  `.claude/rules/macos-and-internet.md` hold here too.
- Before a picture the island leaves the screen with `host.hide(true)`; closing
  it would leave the closed one in the picture. However the tool ends,
  `host.hide(false)` brings it back.
- With `--data-dir` the screenshots folder defaults to
  `<data dir>/screenshots`, so a test's Condu never writes into the user's
  Pictures.
- What can't be converted, and why, is in
  [ANALIZ.md](../../docs/ANALIZ.md) (in Turkish). Do not add HTML or web
  archives.
