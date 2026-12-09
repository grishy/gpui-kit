# NearWord integration fork

The base is [upstream main at 45adedab](https://github.com/longbridge/gpui-kit/commit/45adedabab7895d05c5cd994d4a787bdbce48e2a):
Kit 0.13.0 plus 59 commits, which pins GPUI 0.3.16.
Use the default backend; the optional Fast backend is not qualified here.

## Layout

`main` is the upstream commit plus one stack, in this order. Commits are named
by subject here because a refresh gives them new hashes.

| Commits | What they are |
| --- | --- |
| `vendor: import unmodified GPUI …` | The crates.io archives of `gpui-pre`, `gpui-pre-macos` and `gpui-pre-windows`, untouched. |
| `gpui: …`, `windows: …`, `macos: …` | One GPUI fix each. For Zed, not for Kit. |
| `select: …`, `list: keep …`, `list: restore …`, `test: …` | Kit fixes that can go upstream. |
| `list: name actionable rows …` | NearWord only; see below. |
| `fork: …` | The `[patch.crates-io]` wiring, the removed release and docs workflows, `script/clipboard-test.ps1`, this file. |

To see **our GPUI changes**:

    git diff "$(git log --grep='^vendor: import' -1 --format=%H)"..HEAD -- vendor

## Refreshing

1. Fetch upstream `main` and read the GPUI version from its `Cargo.toml`.
   Branch from that commit.
2. Download the three archives of that version from crates.io and compare each
   SHA-256 with the checksum in upstream's `Cargo.lock`. Replace the three
   `vendor/` directories with the archive contents and commit them alone.
3. `git cherry-pick <old import>..<old head>`. Git merges the fixes against the
   old import; plain `patch` does not. Drop a fix that upstream now carries.
4. Take `Cargo.lock` from upstream and let Cargo rewrite the three entries.
5. Run the checks in the table below, then NearWord's `just check`.
6. Before `main` is overwritten, tag its old head `archive/nearword-<short hash>`
   and push that one tag: released NearWord versions pin the commit. Do not
   push other tags.

Kit tests need the `test-support` feature, as upstream's CI runs them:

    cargo test -p gpui-base -p gpui-component --features gpui-component/test-support --lib --tests
    cargo test --manifest-path vendor/gpui-pre-macos/Cargo.toml --test reopen

Actions are disabled in this repository's settings. The release and docs
workflows are removed; do not restore them.

## Behavior to preserve

| Owner | Behavior | Where to verify |
| --- | --- | --- |
| GPUI core | Layout and paint agree on hover after keyboard input or a window bounds change | NearWord desktop `gpui-hover-regression` |
| GPUI Windows | Writes use the existing clipboard owner HWND; reads do not claim ownership | Platform clipboard unit test on a private Windows window station |
| GPUI macOS | Reopen invokes the callback for either visibility flag, outside the lock | macOS `reopen` test: native ABI, re-entry and fallback |
| Base Select | Click toggles; accessibility Expand/Collapse are idempotent and unavailable when disabled | Base library and NearWord `gpui-select-accessibility` tests |
| Component List and Select | Focusable rows have names; only the latest query wins; search preserves a valid cursor and shows the committed Select value | Component library tests and NearWord pickers |

## What to send upstream

The fork shrinks only when these land. Start each Kit PR from upstream main and
take the commits for one row; Kit fixes do not need the vendored GPUI.

| Kit commit | Scope |
| --- | --- |
| `select: expose idempotent accessibility expand and collapse` | Base Select: explicit Expand/Collapse in addition to the Click action from [#2973](https://github.com/longbridge/gpui-kit/pull/2973). |
| `select: render the committed value while filtering` | Component Select: show the committed value while filtering, including a custom title. |
| `list: restore a valid keyboard cursor after search`, `list: keep async search results and selection in sync` | Component List: restore a valid cursor after search, preserve user moves that still exist, and cancel stale results when typing back to an earlier query. |

**Not a Kit PR as written:** `list: name actionable rows for NearWord
compatibility`. The maintainer asked for the **item**, not the list delegate,
to own its accessible name in [#2977](https://github.com/longbridge/gpui-kit/pull/2977).
Upstream's `ListItem::accessibility_label` names an inner element that has no
role, so no accessibility node carries it; the node with the `ListItem` role,
the click and the selection is the List's own row wrapper, and only this
commit names it. Keep it until upstream names that wrapper.

**For Zed, not Kit:** port the hover, Windows clipboard and macOS reopen
commits independently to the corresponding crates in
[Zed](https://github.com/zed-industries/zed). They target the packaged
sources, not Zed main. Do not send the imported crates or the fork wiring.
Once Zed ships a fix in Kit's selected GPUI snapshot, verify the regression
without our commit and drop it.

### Windows clipboard regression

Ordinary test runs skip this test: it must not touch the interactive
clipboard. `script/clipboard-test.ps1` creates a window station named
`NearWordClipboard-<UUID>` with one desktop, runs the test there and closes
the station, which discards its clipboard:

    cargo test --manifest-path vendor\gpui-pre-windows\Cargo.toml --lib --no-run
    powershell -ExecutionPolicy Bypass -File script\clipboard-test.ps1 <test binary>

Run the script elevated: Windows lets only administrators name a window
station.

The test checks its actual station before accessing the clipboard. Include
this guard when porting the clipboard owner test upstream.

## Consumer

NearWord pins the Kit facade and the three root `[patch.crates-io]` entries
to the same fork commit. The remaining GPUI packages come from the matching
published family. No setup script, generated branch or Cargo cache edits are
needed. Remove an override when the matching upstream snapshot passes its
regression without it. Source or cross-compilation evidence does not replace
testing clipboard ownership on Windows.
