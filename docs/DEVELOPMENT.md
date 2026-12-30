# Developing Nota

## Build for development

```sh
xcodegen generate
xcodebuild -project Nota.xcodeproj -scheme Nota -configuration Debug build
```

Or just open `Nota.xcodeproj`. Note that a Debug build carries the same
bundle ID as the installed copy, so run one or the other, not both.

## Signing, and why it matters here

macOS keys Screen Recording and Accessibility grants to an app's code
signature. Under an ad-hoc signature every rebuild changes that signature and
macOS silently revokes both grants, so you re-approve after every single build.

An Apple Development certificate fixes this. The designated requirement then
binds to the bundle ID and the certificate rather than a binary hash:

```
identifier "dev.nota.Nota" and anchor apple generic and
certificate leaf[subject.CN] = "Apple Development: ..."
```

Rebuilds keep satisfying that, so the grants persist. A free Apple ID is
enough; the paid Developer Program is not needed. Add it in Xcode > Settings >
Accounts, then Manage Certificates > + > Apple Development. Set
`DEVELOPMENT_TEAM` in `project.yml` to the `OU` field of the certificate
subject.

Signing is Manual rather than Automatic on purpose. A macOS app signed for
local development needs no provisioning profile as long as its entitlements
don't require one, and ours don't, which avoids the profile dance entirely.

### If `find-identity` reports zero valid identities

A certificate can exist and still be invalid because its **intermediate** is
missing or expired. Check what is actually wrong:

```sh
security find-identity -p codesigning     # lists it even when invalid
security find-certificate -c "Apple Worldwide Developer Relations Certification Authority" \
  -p | openssl x509 -noout -subject -dates
```

Current certificates are issued by WWDR **G3**. The original WWDR intermediate
expired in February 2023, and if that is the only one in the keychain the chain
cannot be built. Install the current one:

```sh
curl -fsSLO https://www.apple.com/certificateauthority/AppleWWDRCAG3.cer
security add-certificates -k ~/Library/Keychains/login.keychain-db AppleWWDRCAG3.cer
```

After changing how the app is signed, clear the grants tied to the old
signature so the prompts come back cleanly:

```sh
for s in Accessibility ScreenCapture Microphone AppleEvents; do
  tccutil reset $s dev.nota.Nota
done
```

## What keeps the model idle

The readers run on a timer, so nearly every tick describes a screen that has not
meaningfully changed. `GuidanceEngine` applies three rules before anything
reaches a model, and they matter more than the prompts do:

- Reads are flattened into a `ContextBrief` and compared by a fingerprint of the
  text that *would be sent*. A moving mouse or a clock in a window title is not
  an event.
- A brief that differs from the last one re-arms a 1.2 s settle timer, so
  nothing runs while a command is still being typed.
- Triage gates guidance. The longer call only happens after a yes, and the
  in-flight request is cancelled as soon as the screen changes under it.

Triage is also deliberately biased toward silence — a successful command, long
output, an empty cell and a non-blocking warning all have to come back false,
because interrupting someone who is working is worse than staying quiet. The
Context Inspector shows each verdict with its reason and the exact text the
model saw, which is where to look when a verdict seems wrong.

## The sidecar

```sh
brew install uv
sidecar/setup.sh          # virtualenv, MLX, CA bundle, reachability check
sidecar/run.sh            # start it
sidecar/run.sh --stub     # start it with no weights
sidecar/.venv/bin/python sidecar/test_prompt.py
```

`setup.sh` is safe to re-run.

Tier 2 triages and Tier 3 writes, which follows what each is actually good at.
`TieredGuidanceProvider` composes them, and Tier 3 is optional: the sidecar
holds gigabytes of weights in a separate process and will often not be running,
in which case Tier 2 writes the card as before. That is worse advice, not no
advice, and the inspector's "Written by" row says which one answered.

It is an HTTP server on loopback rather than a subprocess the app spawns, for
two reasons. Loading a 27B model takes tens of seconds and Nota is a login
item that gets quit and relaunched, so tying the weights to the app's lifetime
would pay that cost every time. And a crash inside MLX cannot take the menu-bar
app down with it. It binds `127.0.0.1` only: this process receives the contents
of the screen and must never be reachable from the network.

`--stub` answers from the screen text without a model, deriving its reply from
the brief it was given rather than returning a constant, so a wiring bug that
drops the brief still shows up as a wrong answer. That is what makes the whole
path testable before any weights exist.

The parsing is the part worth testing, and `test_prompt.py` covers it without a
model. A local model wraps its JSON in a fence, in prose, or in a `<think>`
block, inconsistently, and formulas and shell snippets put braces inside string
values — which is why `_first_json_object` counts depth rather than matching a
regex.

Two environment problems are worth knowing about, because both present as
something else entirely.

**Python does not use the macOS keychain.** It ships its own CA list via
`certifi`, so on a network that terminates TLS for inspection every HTTPS call
from Python dies with `CERTIFICATE_VERIFY_FAILED: self-signed certificate in
certificate chain` while `curl` and the browser work fine. `setup.sh` appends
the machine's own trusted roots to certifi's bundle and writes
`.venv/nota-ca.pem`; pass it as `SSL_CERT_FILE`. Disabling verification would
also make the error go away and is the wrong trade.

**The weights come from a different host than the API.** `huggingface.co`
serves metadata and small files; the model shards come from `us.aws.cdn.hf.co`
and `cas-server.xethub.hf.co`. A filtering proxy that allows the first and
blocks the rest fails in a thoroughly misleading way: `hf download` reports
`503 Service Unavailable` from the CDN, which reads like an outage at
HuggingFace rather than a local policy, and the returned body is the proxy's own
block page. `setup.sh` range-requests a shard and says so plainly instead.

Once the weights are cached under `~/.cache/huggingface` the sidecar never needs
the network again, so fetching them once on an unfiltered network is enough.

## Layout

```
app/Sources/Context/    Tier 0 and 1: what happened, and the cheap description of it
app/Sources/Guidance/   Tier 2: triage, guidance, and the engine that rations calls
app/Sources/Overlay/    The floating card
probe/                  Fixture-driven harness for the prompts
sidecar/                Python MLX sidecar: vision-language model + TTS
tools/render-icon.swift Draws the app icon; run it to regenerate the .appiconset
project.yml             XcodeGen spec; Nota.xcodeproj is generated, not committed
```

Swift owns OS integration because it is the only reasonable way to handle TCC
permissions, ScreenCaptureKit, the Accessibility API and `SpeechAnalyzer`.
Python owns inference because `mlx-vlm` and `mlx-audio` are far ahead of
`mlx-swift` for vision-language and TTS work.

## Two constraints worth knowing early

**The overlay must be excluded from capture.** Screen capture uses
`SCContentFilter(display:excludingWindows:)` with the overlay's window ID.
Without it the model reads its own last suggestion off the screen and feeds it
back to itself.

**The App Sandbox has to stay off.** Accessibility access and sending Apple
events to arbitrary applications are both incompatible with it, which also
rules out Mac App Store distribution.

## The probe

```sh
xcodebuild -project Nota.xcodeproj -scheme NotaProbe build
"$(xcodebuild -project Nota.xcodeproj -scheme NotaProbe \
  -showBuildSettings | awk -F' = ' '/ BUILT_PRODUCTS_DIR /{print $2; exit}')/nota-probe"
```

It runs the real `ContextBrief` and provider code against the fixtures in
`probe/Fixtures.swift` and exits non-zero when a verdict disagrees with its
expectation. It shares the sources it exercises rather than copying them, so a
prompt cannot drift away from its test.

Pass `--tiered` to send the writing to the sidecar, which is the shipping
configuration; without it everything runs on the system model, so the two are
comparable over identical fixtures.

Most fixtures are negative cases, because the silence bias is what an innocuous
prompt edit breaks first. The fixtures that expect no brief at all need no
model, so they still run with Apple Intelligence switched off.

Note what the probe does *not* check: it asserts the decision, not the prose. It
passed 13/13 on the run that emitted webpack source.
