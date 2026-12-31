---
paths:
  - "Sources/ConduCore/{Config,ConfigEdit,TOML,SettingsModel,I18n}.swift"
  - "Sources/ConduKit/Settings/**"
  - "Sources/ConduKit/App/ConfigStore.swift"
  - "Resources/lang/**"
---

# Settings and the words the user sees

## How to add a setting

1. `Config.swift`: a field and a default in the matching struct; reading it
   (together with its range) in `Config.parse`. An unknown key or a wrong value
   is reported and the default is used.
2. `SettingsModel.swift`: a row (`SettingRow`) in a box of `pages()`, or of `boxes(of:)`
   when it belongs to a tab; its value in `values()`. If it does nothing in some case,
   name it in `idle()`. The row's id has the form `table.key`. A slider goes exactly as
   far as the range in `Config.parse`.
3. The tests of `SettingsModelTests` (in `ShellLogicTests.swift`) cover the new
   row by themselves; they must stay green. A key without a row fails
   `everyKeyOfTheFileHasARowOrAReasonNotTo`: one that needs none goes, with the
   reason, into the list `setElsewhere` above it.
4. If it needs a permission of macOS, name it in the row (`needs:`): the window
   then says below it whether it is there. A permission Condu did not use before
   is a new case of `Need` (`Permission.swift`) and of `PermissionDesk`.
5. The label the user sees is shown with `tr`, so it needs its lines in the
   language files; `everyPageFitsInEveryLanguage` draws the row in each.

A control of the window is AppKit's own and only draws itself (`SettingsParts.swift`): what is
on or off goes through `DrawnButton.hold`, or VoiceOver doesn't say it. A plain ground is a colour of its
layer, and what is large is drawn into a picture first: a view that draws keeps as much memory as it is large. Colours come from
`SettingsLook`, never a fixed one: the window is light or dark as the Mac is.

To change a key in the file from code, use `host.setConfig(table:key:value:)`
or `ConfigStore.set`; the value is given as TOML (`ConfigEdit.literal`). Only
that one key changes in the text; comments and order stay.

- `ConfigStore` watches the folder and the file: some editors write a new file and
  move it over the old one, some write into it. A change is read after a 0.2 s wait.
- `ConfigStore.set` does not write a value that would raise the number of
  problems in the file or leave it unreadable as a whole, nor anything while it
  already is (`stuck`); it then answers false.

## Words and translations

How a language file is written is in
[CONTRIBUTING.md](../../CONTRIBUTING.md#translations). In the code:

- The key is the English text itself: `tr("Quit Condu")`,
  `trf("{} items", count)`. Always call it with a string literal: only those are
  seen by `scripts/check-lang.py`. Where a text has to be kept as data (the rows
  of Settings, the names of tabs), a drawing test must show it: then
  `Tests/ConduKitTests/Languages.swift` finds the language without its line.
- A text a tab keeps and draws later (a note, a popup) is in the fit test too,
  as soon as one test brings it up through `Draw.panel` or `FakeHost.show`.
- A date is written by `DateText`, which knows the order each language wants.
- Texts that come from macOS, from apps and from files are not translated.
