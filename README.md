# Monocle

A focus timer for macOS: one task sits in the "lens" while the rest of your queue stays out of focus.

- Queue up tasks, then work through them one at a time; the lens bezel is the clock
- Keyboard-first: `space` start/pause, `return` finish and pull the next task, `s` send to the back, `q` queue, `a` add
- Follows light/dark mode, can float on top, and parks in the menu bar when closed
- Native SwiftUI; the app icon is drawn with Core Graphics at build time

**Built with:** Swift · SwiftUI · Observation · Core Graphics

## Build

```
./build.sh
```

Produces `Monocle.app`. Needs only the Xcode Command Line Tools (macOS 14+). The first web-based version is kept in `Legacy/`.
