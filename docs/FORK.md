# NearWord integration fork

The base is [upstream main at eb183b77](https://github.com/longbridge/gpui-kit/commit/eb183b773db46013535c014f7204b028b5730694):
Kit 0.13.0 plus 286 commits, which pins the official GPUI 0.3.0 crates.
Use the default backend; the optional Fast backend is not qualified here.

## Layout

`main` is the upstream commit plus one stack, in this order. Commits are named
by subject here because a refresh gives them new hashes.

| Commits | What they are |
| --- | --- |
| `vendor: import unmodified GPUI …` | The crates.io archives of `gpui`, `gpui_platform_macos` and `gpui_platform_windows`, untouched. |
| `gpui: …`, `windows: …`, `macos: …` | One GPUI fix each. For GPUI, not for Kit. |
| `list: restore …`, `list: keep …`, `test: …` | Kit fixes that can go upstream. |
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
    cargo test --manifest-path vendor/gpui_platform_macos/Cargo.toml --test reopen

Actions are disabled in this repository's settings. The release and docs
workflows are removed; do not restore them.

## Behavior to preserve

| Owner | Behavior | Where to verify |
| --- | --- | --- |
| GPUI core | Layout and paint agree on hover after keyboard input or a window bounds change | NearWord desktop `gpui-hover-regression` |
| GPUI Windows | Writes use the existing clipboard owner HWND; reads do not claim ownership | Platform clipboard unit test on a private Windows window station |
| GPUI macOS | Reopen invokes the callback for either visibility flag, outside the lock | macOS `reopen` test: native ABI, re-entry and fallback |
| Component List | Only the latest query wins; search keeps a valid cursor and returns it to the delegate's preferred row | Component library tests and NearWord pickers |

Upstream carries three earlier fork commits since this base: Select
Expand/Collapse ([#4750](https://github.com/longbridge/gpui-kit/pull/4750)), the
committed Select value while filtering
([#4666](https://github.com/longbridge/gpui-kit/pull/4666)) and names on List
rows ([#4492](https://github.com/longbridge/gpui-kit/pull/4492)). NearWord's
`gpui-select-accessibility` test and its pickers still depend on them.

## What to send upstream

The fork shrinks only when these land. Start each Kit PR from upstream main and
take the commits for one row; Kit fixes do not need the vendored GPUI.

| Kit commit | Scope |
| --- | --- |
| `list: restore a valid keyboard cursor after search`, `list: keep async search results and selection in sync` | Component List: restore a valid cursor after search, preserve user moves that still exist, and cancel stale results when typing back to an earlier query. |

**For GPUI, not Kit:** port the hover, Windows clipboard and macOS reopen
commits independently to the corresponding crates in
[GPUI](https://github.com/zed-industries/gpui). Do not send the imported crates
or the fork wiring. Once a GPUI release that Kit selects carries a fix, verify
the regression without our commit and drop it.

### Windows clipboard regression

Ordinary test runs skip this test: it must not touch the interactive
clipboard. `script/clipboard-test.ps1` creates a window station named
`NearWordClipboard-<UUID>` with one desktop, runs the test there and closes
the station, which discards its clipboard:

    cargo test --manifest-path vendor\gpui_platform_windows\Cargo.toml --lib --no-run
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
