# Island

Personal macOS Dynamic Island: a notch music player in Swift. Start with `bridge.md` (current state), then `docs/PRD.md` and `docs/ARCHITECTURE.md`.

- Test with `swift test`. Build with `./scripts/bundle.sh`. Look at it with `./scripts/sample.sh start`, and always finish with `./scripts/sample.sh stop`.
- Run one Swift build at a time.
- No outside packages, and no code from Atoll or Boring Notch (GPL-3.0).
- The only network code is `CoverFinder.swift`. Never log song titles or save audio.
- The island must never take keyboard focus.
- Ask before touching the owner's music or taking over their screen.
- Do not commit or push unless asked. Pushing `main` publishes a release.
- After a change, update `bridge.md`, and the PRD or architecture notes if they are affected.
