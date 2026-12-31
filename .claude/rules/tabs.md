---
paths:
  - "Sources/ConduKit/Panels/**"
  - "Sources/ConduKit/Island/**"
  - "Sources/ConduKit/UI/**"
  - "Sources/ConduCore/PanelID.swift"
  - "Sources/ConduCore/Popups.swift"
  - "Sources/ConduCore/Geometry.swift"
---

# Tabs, the island and drawing

A change to how it looks is drawn and agreed on first: [design.md](design.md).

## How to write a tab (panel)

1. Write a `Panel` subclass under `Sources/ConduKit/Panels/`. Put the logic
   (parsing, ordering, arithmetic) into `ConduCore` as pure functions and test
   it there.
2. Add a line to the dictionary in `PanelRegistry.registerAll()`:
   `.notes: { NotesPanel(host: $0) }`. A tab that is not registered becomes a
   `ComingPanel` that says "Coming in a later version". Good examples:

   | Look at | For |
   |---|---|
   | `NotesPanel` | the plainest tab |
   | `CalendarPanel` | work that goes on while the island is closed |
   | `SearchPanel` | background results, keys |
   | `ShelfPanel` | files dragged in and out |
   | `WallpapersPanel` | things fetched from the internet |
   | `TaskPanel` | the Mac read only while the tab is open |
   | `ControlsPanel` | the Mac's switches behind adapters, a permission that may be missing |
   | `ToolsPanel` | a program started, results handed over, a drop taken only while the tab is in front |

3. Draw with `Painter` inside `draw(_ p: Painter, _ r: Rect)`: `text`,
   `symbol`, `fill`, `card`, `button`, `iconButton`, `chip`, `toggle`,
   `slider`, `progress`, `empty`, `scroll`, `image`, `polygon`. Coordinates are
   in points, with the origin at the top left. Draw only inside the `r` you are
   given.
4. Everything that can be clicked is a hit region: `p.hit(rect,
   Action("delete", "note-42"))`. Call `hit` before drawing that region's
   content (so the highlight stays underneath). `button`, `chip` and `toggle`
   do this themselves. The click lands in `act(_ action:)`; if dragging is
   needed, override `press(_:)` (`Press.phase`, `Press.fraction`). The ids
   `"tab"`, `"popup"`, `"scroll"` and `"island.open"` belong to the island.
   A sign that doesn't explain itself gets a name (`iconButton(…, says:)`, or `p.says`); an ×,
   a + or an arrow doesn't. Two buttons on the screen never share an `Action`: both would light
   up under the pointer. What can't be taken back is done only `if meant(action)`, and drawn as a
   question while `asked(action)`.
5. A text field: `p.field("title", in: rect, text: value, placeholder:
   tr("…"))`. Live, the view puts a real `NSTextField`/`NSTextView` there; in
   a picture the text is drawn. A change comes through `fieldChanged`, Enter
   through `fieldCommitted`. To give it the keyboard, `host.focus("title")`;
   `keyboardField` names the field that takes it when the tab is opened. `style:`
   makes it one large line (Search) or gives it a title (Notes).
6. A scrolling list: `p.scroll(in:contentHeight:&scroll) { offset in … }`; with
   `across: true` it goes sideways.
7. Everything that opens onto macOS or the internet is taken from
   `host.services`; slow work goes through `Work`. See
   `.claude/rules/macos-and-internet.md`. Files and links are opened and shown
   only with `host.open(url)` and `host.reveal(url)` (E2E catches these).
8. Stored data is read and written with `Kept<T>("notes.json", gate:
   host.gate)`. While the user types, save after a short pause with `Debounce`;
   in `closed()` and `stop()` write what is pending at once (`flush`). What the
   user wrote is written with `keep { … }`, which says so when it fails, and
   `keepAgain()` in `closed()` and `stop()`. For time
   use `Now.date`, `Now.uptimeMs` and `WallClock`, not `Date()`: the tests move
   the clock. Date and time texts are written with `DateText`.
9. Shown in the closed island (like music): `isLive` and `drawClosed`. A count:
   `badge`. To keep the island open while a field has the keyboard:
   `holdsOpen`. Work that must go on while the island is closed lives in
   `start()` and `stop()`. Files dragged onto the island go to the tab whose
   `accepts(_:)` says yes (`dropped(_:)`); a region made with `p.hit(…,
   draggable: true)` can be dragged out (`dragItems`, `dragOperations`,
   `dragEnded`).
   A timer that only shows something, or follows what a person does, rests while `host.away` (nobody
   can see the screen) or not `host.onView` (nor the island): set it in one place and call that from
   `viewChanged()` too. Work of a tab that is not in front never redraws the one that is.
10. `debugState()` gives the summary E2E looks at: counts and names, never
    content.
11. `host.redraw()`, `host.show(_:)` and `host.liveChanged()` can be called
    from any thread.
12. Add a drawing test and an E2E scenario, and update `docs/GUIDE.md`.

A new kind of tab (one that is not in `PanelID`) also needs a case, a title and
symbols there. It doesn't show for users who have their own `panels` list until
they switch it on in Settings.

## Drawing

- **While the island opens, a tab is not drawn in every frame.** It is drawn
  once into a picture, and the frames of the movement show that
  (`MovingContent`). It is drawn again when it asks for it (`host.redraw()`),
  when the pointer comes onto something else, and in every frame while it says
  that it moves (`p.requestFrame()`). So what must change while the island
  opens has to ask; nothing may count on `draw` being called 60 times a second.
- While frames are drawn anyway (the island moves, a list glides),
  `host.redraw()` draws nothing by itself: what was asked for is shown by the
  next frame, a sixtieth of a second later at most.
- `opened()` is called before the island sets out for its size. `host.moving`
  says whether it is still on its way; the Task Manager waits for it before
  its first look at the Mac, so as not to measure its own opening.
- `Painter.text` centres the text vertically in its rectangle. Give the text
  only the line height it needs, or use `top: true`.
- `p.measure` measures one line unless told otherwise; for text that may wrap
  give it `lines:` (and the `width:` it has).
- `Rect.cutLeft`, `cutRight`, `cutTop` and `cutBottom` all give back (the piece
  cut off, the rest), in that order: `cutRight(44)` gives the right 44 first.
- The content of the hanging island is narrower than `expanded_w`: the
  shoulders take 12 points on each side, and the tab's body is inset by another
  14 on each side.
- On a screen with a notch, the tabs stand on both sides of it, in the `topInset` at
  the top of the open island; nothing else is drawn there. `layout.tabBody` is what a
  tab gets. What a tab puts behind that, out to the island's edges (a cover), it
  draws in `ground`.
- `p.edge(value, action)` shows on the island's lower edge how far something is that
  goes on by itself, open or closed. Only that; with an action the edge can be dragged.
- A tab's one large line is written with `round: true`; what it says when it has
  nothing to show, with `p.quiet`.
- Text fields are placed after drawing, not during it
  (`IslandCanvas.setFields`). Do not add or remove views while drawing.
- `SVGIcon` reads paths, circles and rectangles filled with a colour or a
  gradient, and nothing else. A new file in `Resources/brands` that uses more
  of SVG has to be simplified; `everyBrandPictureThatComesWithTheAppIsRead`
  tells. `p.brand(name, in:)` answers false when it can't draw one; the tab then
  draws an SF Symbol.

## The closed island and popups

- A popup that arrives while the island is open, hidden or paused, or the Mac is
  locked, is dropped.
  One that must be seen says `canWait: true` and is shown later. Only the
  answer to a volume key (`overFullscreen`) shows over an app in full screen.
- A word popup (`Popup.Kind.word`) draws its **title** only: put the state there
  ("Muted"), and the thing it is about ("Microphone") in the body.
- A tab that is live while the island is closed and is not Music (the timer)
  keeps the closed island at the "collapsed" size. Only Music, and the Calendar's
  countdown to what comes next, get the wider one with room for a title, and only with `[island] music_title = true` (off
  by default; `music_line = true` keeps the thin line instead). On a notch the
  cover is in the left ear and the bars are in the right; with `music_title` the
  title stands beside the cover and the artist beside the bars.
- Which live tab shows is `IslandController.livePanel`: the first in the user's order, the
  Calendar last. In the `edge` size (a notch, and no room beside it) a tab draws its
  `p.edge` and nothing else: `guard !layout.onlyEdge`.
- **Something drawn in the closed island moves only while the island does.**
  What must go on moving is a layer with a repeating animation, not a timer:
  `p.rhythm(in:)` and `RhythmBars`. It is taken away when the island opens,
  hides or the song stops, and "Reduce motion" keeps it still. (The edge is too slow
  to be seen moving: a draw every three seconds is enough for it.) Its layer is
  above the canvas by `zPosition`, which `CALayer.render(in:)` ignores: a
  picture made that way lacks the bars though the screen has them.

## Single tabs

- **Opening an app** goes through `openApplication`, never
  `NSWorkspace.open(url)` (`IslandController.open` sees to it): opened like a
  file, macOS tries to hand on the right to write into the app, refuses it, and
  shows the user a notice that Condu "was prevented from modifying apps".
- **Search** finds an app by the name macOS shows in the user's language and by
  its file's name; test both.
- **Wallpapers** holds the cards of the section on view in memory, and drops
  them when the section changes and when the tab closes; they are read again
  from `wallpapers/small/`.
- **Quick Controls** posts `ControlsPanel.usedBluetooth` whenever Bluetooth may
  have become readable (its list was opened, macOS' question was answered);
  `SystemPopups` then listens to it by name, until then through
  `services.wireless`.
- **A dropped file:** the island decides which tab gets it (`dragEntered`; why is in
  TEKNIK-TASARIM.md, section 6). Do not make `accepts(_:)` check whether the tab is
  open: the island is usually closed when a file arrives.
- **Tools** looks for LibreOffice when it opens and
  when files come in (`hasOffice`), not at every draw.
