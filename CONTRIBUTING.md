# Contributing

1. Pick an [issue](../../issues) and branch from `main`.
2. Read [docs/INTERFACES.md](docs/INTERFACES.md). If a shared interface must change, do that in its own pull request.
3. Run the checks:
   ```
   godot --headless --import
   godot --headless --fixed-fps 60 tests/run.tscn
   godot --headless --fixed-fps 60 tests/run.tscn -- rules   # one suite
   pip install gdtoolkit && gdlint src maps tests tools
   ```
4. For anything visible, attach a capture: `tools/capture.sh /tmp/shots --at=6,12`.
5. To hand someone a Windows build: `tools/windows/package.sh NAME` makes `build/NAME.zip`.
6. Add a line to [CHANGELOG.md](CHANGELOG.md).

## Rules that keep the game honest

- A fall is a function of time alone. No physics or unseeded randomness inside `_pose()`.
- Bots use `CarInput` like everyone else and get no extra speed or knowledge.
- Every map must pass the combination tests in all eight states.
- Only original or properly licensed assets. Log each one in [docs/ASSETS.md](docs/ASSETS.md) in the same pull request. No real brands, and nothing copied from another game.
- Never commit secrets or signing keys.
