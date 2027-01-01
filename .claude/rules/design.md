---
paths:
  - "design/**"
---

# The design, drawn before the code

`design/` holds how Condu is to look: every tab in every state, the closed island,
the colours and the icon. What the user has said yes to there is what the code is
built after. It is not part of the app.

| File | What it holds |
|---|---|
| `design/kit.py` | the colours, the icons, the small parts, the island |
| `design/screens.py` | the tabs and their states: a function for each, `ROWS` lists them |
| `design/settings.py` | the Settings window: its pages, light and dark |
| `design/talk.py` | the first start, and what an update brings |
| `design/dmg.py` | the window the download opens |
| `design/build.py` | the frames' places, the live island, the icon, the light theme |

## A change to what the user sees

1. Draw it here first: a new state is a new frame in its tab's row.
2. `make design` writes the frames and `build/design/preview.html`, which shows them
   all in a browser. Look at it: nothing cut, nothing past the island's edge.
3. Bring the user's canvas up to date (below) and say which frames changed.
4. Wait for the user's yes. Only then the code.
5. If the code has to differ (a text too long in another language, something macOS
   does not allow), the drawing is changed too, and the user is told.

A fix that changes nothing in the look needs no drawing.

## What a drawing has to hold

- **Only what the app can do,** or what the roadmap plans, and then say which version
  brings it. Made-up content, never the user's.
- **Every button the tab has today.** List the `Action("…")` of its panel in
  `Sources/ConduKit/Panels/` and find each one in the drawing; the way to a second page
  (the followed calendars) was forgotten once. What shows only under the pointer is
  drawn on one row.
- Every tab stays one click away, and its place never moves.
- The edge only shows something that goes on: a song, a timer, an event that comes near,
  a conversion, a download.
- What is drawn behind the notch nobody sees: there are no pixels.

## The canvas

The user looks at the frames, and writes comments, on a canvas on claude.ai that is
theirs alone; its files are those of `build/design/project`. This folder is the source.
Before writing there, compare the canvas's files with the last ones sent: what the user
changed by hand is first carried over into `design/`. Send only the frames that changed.
