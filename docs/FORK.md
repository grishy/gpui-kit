# NearWord integration fork

This branch builds on [GPUI Kit 1.0.0](https://github.com/longbridge/gpui-kit/tree/v1.0.0).
NearWord pins this Kit by commit and uses its default backend. It needs no
Cargo patches. Keep old revisions reachable for existing consumers.

## What differs

- **Component List:** after filtering, prefer the committed choice if it is
  still present, otherwise use the first available row or no cursor. A later
  query supersedes the previous search, including when typing back to the
  original text. Preserve navigation while results arrive if the row survives.
- **Native assets:** drop `debug-embed` once upstream's debug builds render
  bundled icons on a different machine without the build host's source tree.
- **Engine:** the [workspace manifest](../Cargo.toml) pins
  [NearWord's GPUI fork](https://github.com/grishy/gpui) for hover hit testing,
  Windows clipboard ownership and macOS reopen. Those fixes belong there,
  not in Kit. Keep release and docs workflows out of this fork.

## Refresh

Start a new branch at a compatible Kit release. Check each regression without
its patch before replaying it. Pin all five official GPUI workspace entries
to the same engine commit based on the exact release Kit expects, keeping
the existing package aliases and features. Leave the separate macro and
optional Fast dependencies alone. Refresh Cargo.lock with Cargo.

    bun script/check-gpui-pin.ts
    cargo test --locked -p gpui-base -p gpui-component --features gpui-component/test-support --lib --tests

Run the engine's native reopen and isolated clipboard tests, then check the
consumer's locked graph for one active GPUI runtime. Verify
`gpui-hover-regression`, `gpui-disabled-accessibility` and the real pickers
on macOS and Windows. Test suites built against old pins do not qualify the
new branch.
