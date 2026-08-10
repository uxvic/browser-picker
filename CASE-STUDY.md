# The Mac feature that doesn't exist, so I built it

## Building Browser Picker — a story in problems, dead-ends, and the gap between "it renders" and "it works"

---

### The friction nobody fixes

I run two browsers. One is work, one is personal. Not by accident — it's how I keep
the two halves of my brain from leaking into each other. Work tabs in one, life in
the other.

The problem shows up the second I click a link. A friend sends a YouTube video in
the wrong window. A work doc opens in my personal browser, logged into the wrong
account. Every time, the same little tax: copy the URL, switch browsers, paste,
go. Ten seconds. Forty times a day. Forever.

iPhone solved this years ago — if you haven't picked a default browser, iOS just
asks. macOS never got the memo. One default browser, take it or leave it.

So the question that started everything: **can I make my Mac ask me, every time,
which browser should open this link?**

### "Is this even allowed?"

First instinct was that Apple would never let an app sit in the middle of every
link you click. Turns out they do — you just have to think about it sideways.

There's no API to "inject a chooser into the link-opening flow." Instead, the
trick is almost cheeky: **you make your own app the default browser.** macOS dutifully
hands it every `http`/`https` link. Your app reads the URL, shows a picker, and
relaunches the *real* browser you chose. Apps like Velja and Choosy already prove
it works, with public, App-Store-safe APIs. No hacks, no disabled security.

Good. It's buildable. Now the interesting part.

### A weird constraint: I was building blind

Here's the thing that shaped this entire build. The environment I was building in
couldn't *see* the app. No screen recording, no screenshots of a running Mac app.
For a tool whose entire reason to exist is a little floating window, that's like
designing a poster with the lights off.

So I made a rule: prove everything I can without eyes. I rendered the SwiftUI views
to PNG files offscreen and inspected those. I read logs. I checked process IDs to
see if the app was alive or had quietly died. It worked shockingly well — right up
until it didn't, in ways I'll get to.

### Dragon #1: the app that refused to launch

I built the smallest possible version first — an app that becomes the default
browser, catches one clicked link, and reopens it in a hardcoded browser. Prove the
pipeline before building anything pretty.

It compiled. It registered. I told macOS to open a link with it and got:

```
kLSIncompatibleSystemVersionErr (-10825)
```

The app was refusing to run because macOS thought it required a *newer* OS than the
one it was sitting on. The compiler had stamped the binary with a minimum-OS of
**28.0**. The Mac was on **27**. One number, and the whole thing was dead on arrival.

The fix was one line — pin the deployment target. But the lesson stuck: on a brand
new OS, the defaults lie to you. After that, the pipeline lit up green. A clicked
link flowed straight through my app and into Arc, then Chrome, then Brave, then
Safari. The hard part — *can this even work* — was answered. Yes.

### The picker comes to life (on paper)

Then the fun part: the actual chooser. A floating, translucent panel that appears
at your cursor with your browsers as big icons, number badges for keyboard people,
the destination URL right there so you can see where you're about to go. Click, or
press 1–6, or arrow over and hit return.

I couldn't see it run, so I rendered it to an image. There it was: clean, native,
the duplicate Brave correctly de-duplicated, six real browsers with real icons. It
*looked* done.

That word — "looked" — is where the story turns.

### Dragon #2: "I click a link and nothing happens"

I shipped the picker, set it as my default browser, and asked the obvious question:
does it actually work when a human clicks?

It didn't. Click a link — nothing. And because my app was now *the default browser*,
"nothing" meant every link on my Mac was broken. I'd built a beautiful tollbooth
that swallowed every car.

This is the failure mode offscreen renders can't catch. The view rendered
perfectly to a PNG because rendering a view and *presenting a real window* are two
different code paths. So I made the app run in the foreground and print its dying
words to the console. There it was:

```
window behavior cannot be both CanJoinAllSpaces and MoveToActiveSpace
```

I'd set two window flags that macOS treats as mutually exclusive. Every single time
the picker tried to appear, it threw an exception and crashed — and macOS, helpfully,
relaunched it so it could crash again. Two lines changed, and the picker finally
appeared on a real screen, took focus, and accepted a click.

The takeaway I keep coming back to: **"it compiles and renders" is not "it works."**
The most important bug in the whole project was invisible to every check I had,
until I made the thing actually run and tell me why it was dying.

### The engine: rules that learn where things go

Always-asking is great, but I click some links a hundred times a week. Slack always
goes to work. Figma always goes to work. So I built a routing engine: type a pattern
like `*.slack.com` or `github.com`, point it at a browser, and matching links skip
the picker entirely. Everything else still asks.

The part I'm quietly proud of is the boring part: a bare `github.com` matches
`github.com` and its subdomains — but **not** `github.com.phishing.net`. I wrote
that check as eleven little tests and watched all eleven pass, including the nasty
lookalikes. A browser picker is, secretly, a security tool — it's the one moment
you see a URL before you commit to it. It should never be fooled by a domain that
merely *looks* right.

### The picker that wouldn't sit still

I started using it daily, and a paper cut showed up immediately. I'd click a link,
the picker would appear, and then I'd three-finger swipe to another desktop to grab
something — and the picker would vanish. Gone. Click the link again.

Two causes: I was closing it the instant it lost focus, and I'd pinned it to the
desktop it was born on. The fix flipped both: pin it to *every* Space so it follows
you, and stop auto-closing on focus loss. Now it waits. It rides along across
desktops and stays put until you pick a browser, hit escape, or close it on purpose.

Then I wanted to drag it out of the way when it covered something. I built that
too — and it silently did nothing. My first approach (an invisible AppKit drag
layer) never received the mouse at all through SwiftUI's hosting view. No crash, no
error, just a panel that wouldn't move. I tore it out and rebuilt it as a real drag
gesture that moves the window by tracking the *screen-space* mouse position, so the
grabbed spot stays glued under your cursor. That one worked.

### The delighters

Once it was solid, I gave it three things that make people smile:

- **Private mode.** Hold shift (or flip a toggle) and the link opens in an
  incognito/private window of whatever browser you pick.
- **Haptics.** A tiny tap in the trackpad as you move across the browsers. You don't
  notice it consciously. You notice when it's gone.
- **Remember this site.** Tick a box in the picker, choose a browser once, and it
  writes itself a rule. The tool learns your habits instead of asking you to
  program it.

### The redesign nobody escapes

I sent the Settings screen to a friend — okay, I looked at it with fresh eyes — and
it was rough. The browser icon inside each rule was *enormous*, the page scrolled
forever with more than a few rules, reordering meant clicking little arrows like
it's 2009, and one toggle was bigger than the others and floating in the middle of
its row.

The giant icon turned out to be a genuinely sneaky SwiftUI quirk: it ignores your
size request when an image lives inside a menu's label, and just draws the icon at
full size. The fix was to hand it an image that was *already* small. The rest:
collapsible sections so a wall of rules folds away, height caps so the window never
balloons, drag-to-reorder instead of arrows, and every switch the same size, pinned
to the right where your eye expects it.

### The wall: shipping it to other people

This is where I hit the one problem money solves and nothing else does. I want to
send this to friends and push updates without making them reinstall anything. And I
don't have a paid Apple Developer account.

The honest truth I had to accept: **there is no free way to make a downloaded Mac
app open without a scary warning.** Notarization is the only thing that removes it,
and notarization costs $99/year. Recent macOS made it stricter, not looser — the old
right-click-to-open trick is gone; a new user has to dig into System Settings and
click "Open Anyway" once.

But the part I actually cared about — *updates* — is free and clean. Sparkle, the
standard Mac updater, signs releases with my own key, hosts them on GitHub for
nothing, and replaces the app in place. No reinstall, no repeat warnings. So the
plan is: one-time "Open Anyway" on first launch, seamless silent updates forever
after. The $99 only buys away that single first-run papercut, and I can pay it the
day this is worth paying for.

### What I actually learned

- **"Renders" is not "runs."** The bug that broke every link on my Mac was invisible
  to every static check and obvious the moment the app ran for real. Build the thing
  that makes it actually execute, early.
- **New platforms lie in their defaults.** A single wrong version number kept the
  app from launching at all.
- **The boring tests are the ones that matter.** The phishing-domain check isn't
  glamorous. It's the whole reason a tool like this is safe to trust.
- **Constraints are a gift.** Building without being able to see the screen forced a
  discipline — render it, log it, prove it — that caught most things and taught me
  exactly where my safety net had holes.
- **Ship the small version first.** The throwaway spike answered the only question
  that could have killed the project, in an afternoon, before I'd fallen in love
  with any of it.

It's a menu-bar app with a little floating window. It is also the thing that finally
deleted a forty-times-a-day papercut I'd just accepted as the cost of using a Mac.
That's the whole pitch.

---

## Social cuts

### X / Twitter thread

**1/**
macOS won't let you choose which browser opens a link. One default, take it or
leave it.

I use one browser for work, one for life. So every wrong-window link is a
copy-paste-switch tax. 40 times a day.

So I built the chooser Apple won't ship. Here's the story 🧵

**2/**
The trick is cheeky: there's no API to "add a picker." So you make YOUR app the
default browser.

macOS hands it every link → it pops a chooser → it relaunches the real browser you
pick. All public APIs. Velja/Choosy already prove it works.

**3/**
Weird constraint: I built this basically blind. The environment couldn't screenshot
a running Mac app.

For a tool that's ENTIRELY a little floating window, that's designing with the
lights off. So I rendered the UI to PNGs and inspected those.

**4/**
Dragon #1: the app refused to launch. `-10825`. macOS thought it needed a newer OS
than it was running on.

The compiler stamped min-OS = 28. My Mac was on 27. One number, dead on arrival.

New platforms lie in their defaults.

**5/**
Then I built the picker. Rendered it offscreen. Looked gorgeous. Felt done.

"Looked" is where it all went wrong.

**6/**
Dragon #2: I set it as my default browser, clicked a link… nothing.

And since my app WAS the default now, "nothing" = every link on my Mac was broken.
I'd built a tollbooth that swallowed every car.

**7/**
The render was perfect because rendering a view ≠ presenting a window. Different
code path.

Ran it in the foreground, caught the dying words: two window flags macOS treats as
mutually exclusive. It crashed on EVERY click and silently relaunched to crash again.

**8/**
Biggest lesson of the whole build:

"It compiles and renders" is NOT "it works."

The most important bug was invisible to every check I had — until I made the thing
actually run and tell me why it was dying.

**9/**
Then the fun: a routing engine (`*.slack.com` → work browser), a picker that
follows you across desktops and won't vanish mid-swipe, drag-to-move, private-window
mode, trackpad haptics, and "remember this site" so it learns your habits.

**10/**
The boring win I'm proudest of: a bare `github.com` rule matches its subdomains but
NOT `github.com.phishing.net`.

A browser picker is secretly a security tool — the one moment you see a URL before
you commit. It can't be fooled by a lookalike.

**11/**
The wall: shipping to friends without a paid Apple dev account.

Honest truth — no free way to kill the first-run warning ($99/yr notarization is the
only one). But updates are free + seamless via Sparkle. First-run papercut, then
silent updates forever.

**12/**
A menu-bar app with a tiny window. Also the thing that deleted a 40x-a-day papercut
I'd accepted as the cost of using a Mac.

Building in public — more soon. What's the macOS papercut you'd build away?

### LinkedIn post

I built the macOS feature Apple won't ship: a "which browser?" chooser for every
link you click.

I run two browsers on purpose — one work, one personal. The daily tax is every
wrong-window link: copy the URL, switch browsers, paste, repeat, forty times a day.
iOS asks you which browser to use. macOS never did.

So I built it. A few things I learned dragging it from idea to working tool:

→ The approach is counterintuitive. There's no API to insert a picker into the
link-opening flow, so you make your own app the default browser. macOS routes every
link to it; it shows a chooser and relaunches the browser you pick. All public,
App-Store-safe APIs.

→ "It renders" is not "it works." I built this in an environment that couldn't see a
running Mac app, so I verified the UI by rendering it to images. It looked finished.
Then I set it as my default browser, clicked a link, and nothing happened — every
link on my Mac was broken, because the picker was crashing on every single click
from two window flags macOS treats as incompatible. That bug was invisible to every
static check and obvious the second the app actually ran. I now reach for "make it
truly execute" far earlier.

→ The unglamorous work is the real work. The detail I'm proudest of is a rule that
matches github.com and its subdomains but refuses github.com.phishing.net. A browser
picker is quietly a security tool — it's the one moment you see a URL before you
commit to it.

→ Some problems only money solves, and that's fine. Shipping a Mac app to others
without a paid developer account means a one-time "Open Anyway" on first launch —
there's no free way around it. But auto-updates are free and seamless. Know which
papercuts are worth $99 and which aren't.

It ended up with a routing engine, a picker that follows you across desktops, drag
support, private-window mode, haptics, and a "remember this site" that learns your
habits. But the whole pitch is simpler than all of that: it deleted a small,
constant annoyance I'd stopped noticing I had.

Building in public — happy to share the messy middle. What's a small thing your
computer should do that it just… doesn't?
