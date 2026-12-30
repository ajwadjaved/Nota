<div align="center">

# Nota

**Help with the small stuff, right when you get stuck.**

A macOS agent that uses Apple's Foundation Models to help you with minor tasks,
entirely on your Mac. An early take on OpenAI's Skydive.

[What it does](#what-it-does) · [Install](#install) · [How it works](#why-it-is-built-in-tiers) · [Developing](docs/DEVELOPMENT.md)

</div>

## What it does

```
  you, at 16:04                              Nota, top-right of your screen
  ────────────────────────────               ─────────────────────────────────
  D14 just went red and you                 ╭───────────────────────────────╮
  have no idea why. The formula             │  Fix the #REF! error in D14   │
  looks fine. You start opening             │  Microsoft Excel · Q3-Budget  │
  sheets to find out what moved.            │                               │
                                            │  ✔  D14 points at Sheet2!B7,  │
                                            │     which no longer exists    │
                                            │  ○  Repoint it at the renamed │
                                            │     Costs range               │
                                            ╰───────────────────────────────╯
```

- **Notices** when something on screen has gone wrong, with no prompt from you.
- **Explains** what it is, in a small card beside your work.
- **Describes** your screen on demand with Cmd-Opt-J.
- **Stays private.** No API keys, no account, nothing leaves the machine.
- **Never touches your work.** It does not click or type.

The name comes from *nota bene*: a note in the margin, beside the work and easy
to ignore.

## Status

A working prototype for terminals and spreadsheets.

| | |
| --- | --- |
| **Watches** | Ghostty, Terminal, iTerm2 and Excel, via the Accessibility API and AppleScript |
| **Decides** | Apple Foundation Models, 0.4-0.8 s, 8/8 correct on the measured screens |
| **Runs** | On-device, with no token cost |

Spotting that something is wrong works well. Suggesting the fix is less
reliable; see [the measurements](#what-the-on-device-model-is-and-is-not-good-at).
Browsers, Teams, OCR and voice are not supported yet.

## Install

```sh
./install.sh
```

Builds Release, installs to `/Applications/Nota.app`, and launches it. Safe
to re-run; it quits the running copy first. Once installed it appears in
Spotlight and Launchpad like any other app, and Settings (Cmd-comma) has a
launch-at-login toggle.

`./uninstall.sh` removes it and resets the privacy grants.

## Requirements

- macOS 26 or later (Apple Foundation Models, `SpeechAnalyzer`)
- Apple Intelligence switched on in System Settings. Being on an eligible Mac is
  not enough; until it is enabled `SystemLanguageModel.availability` reports
  `appleIntelligenceNotEnabled` and the menu-bar item says so
- Apple Silicon; 48 GB unified memory comfortably runs Qwen3.8-27B-4bit
- Xcode 26, XcodeGen (`brew install xcodegen`)
- For the sidecar: uv (`brew install uv`), and about 16 GB of disk for weights

## Why it is built in tiers

Sending screenshots to a model on a timer is the obvious design and the wrong
one. At Claude's high-resolution tier a 3024x1964 screen costs 4,784 visual
tokens per frame, which is roughly $56/day on Haiku at one frame per second.
Running locally removes the dollars but not the latency or the battery drain, so
the same ladder applies: extract structured text where possible, and only wake a
model on a real event.

| Tier | What it does | Cost |
| ---- | ------------ | ---- |
| 0 | Accessibility observers and frontmost-app changes decide something happened at all | ~1 ms |
| 1 | Pull structured context: AX tree, AppleScript for Excel/Word/Numbers, Vision OCR as fallback | ~10-50 ms |
| 2 | Apple Foundation Models triages "does this need help?" from text alone | ~400-800 ms |
| 3 | A local model via MLX writes the actual guidance | ~1-3 s |
| 4 | SpeechTranscriber in, Kokoro-82M out | ~180-500 ms to first audio |

Tier 2 is the load-bearing one. It is free and on-device, so it can run on every
screen event and keep the expensive vision model idle most of the time.

## What the on-device model is and is not good at

Measured with `nota-probe` against fixed screens, the split is sharp and it
did not move across three prompt revisions.

Triage is good. Eight of eight decisions were correct in 0.4-0.8 s: it catches a
missing scheme, a `command not found`, a `#DIV/0!` and a `#REF!`, and it stays
quiet for a clean run, a long successful build, an idle prompt and a
non-blocking `npm warn`. Diagnosis is good too — "Scheme 'Notta' not found in
the project", "xcodegen is not installed".

Writing the fix is not good, and prompting did not save it:

- It invents mechanisms. Early versions produced "Press Command + Shift + A"
  and "open the Formula Auditing Tool", neither of which exists. Banning
  keystrokes and menu paths outright removed those, but not the underlying
  habit.
- It states remembered facts that are wrong. `sudo gem install xcodegen`
  survived every revision; xcodegen is a Homebrew formula.
- It gets the direction backwards. Told that `Notta` is not a scheme in a
  project containing `Nota`, it suggested changing `Nota` to `Notta`.
- Under the sampled retry path it emitted `var __webpack_require__ = ...` into
  a step, which is training data rather than advice.

So the model can tell you reliably *that* something is wrong and *what* is
wrong, and cannot tell you *how to fix it*. `isPlausibleStep` exists to keep the
worst of that off the screen, and a card with no surviving steps is dropped
rather than shown.
