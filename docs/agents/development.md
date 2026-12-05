# Build, verification, and dependencies

## iOS verification

Run the verification commands from the repository root. The full run includes standalone Swift regression tests, static checks, and an unsigned iOS Debug build. The fast run ends after the static checks. Both write artifacts to `.build/`.

## Website verification

From `site/`, run `bun run typecheck` to typecheck the website and `bun run build` to build it.

## Third-party dependencies

Get explicit user confirmation before adding a third-party dependency.
