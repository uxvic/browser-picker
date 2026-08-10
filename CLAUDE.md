# Project notes

<!-- iteration-snapshots:auto v1 -->
## 📸 This project is tracked by the `iteration-snapshots` skill

When the build reaches a **meaningful milestone**, snapshot it automatically using the
`iteration-snapshots` skill — don't stop to ask. A milestone is a turning point in *what is
being built*, not every edit. Snapshot when:

- a visual redesign or layout overhaul lands;
- a feature or flow becomes usable end-to-end for the first time;
- a change of direction (swapped a library, reworked the core interaction/architecture);
- the user signals a substantive change just landed and is good ("ship it", "that's the one")
  — but only when a real milestone-level change preceded it; never on a bare "thanks" /
  "perfect" / "that works" after a trivial edit.

Before snapshotting, make sure the change was actually seen working (the app ran / the
preview rendered) — don't freeze a half-finished or broken state. For a previewable web app,
capture the screenshot FIRST (start the app, screenshot the view that changed), then snapshot.
If it won't run, ask the user rather than recording an empty milestone.

Skip trivial diffs; the engine also auto-skips a snapshot when nothing changed since the last
one (pass `--force` to override). After snapshotting, announce it in ONE plain line (e.g.
`📸 Snapshot v04 — dark mode redesign`) and keep working. Every snapshot is easy to `prune`.
The `build-story` skill turns these into a shareable narrative when asked.
<!-- iteration-snapshots:auto v1 -->
