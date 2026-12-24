# Contributing to Framewise

Thanks for helping out. Small, focused changes are very welcome.

## Build it

Follow the [install guide](docs/INSTALL.md). Use a real iPhone, because the Simulator has no camera. The unit tests do run in the Simulator: press **⌘U**.

## Add or change a coaching rule

1. Add the measurement in `Framewise/Composition/CompositionEngine.swift`.
2. Write its wording in `Framewise/Coach/InstructionWriter.swift`.
3. Set its importance in `Framewise/Coach/PhotographyCoach.swift`.
4. Add a test in `FramewiseTests/` for when it should speak and when it should stay quiet.

New files inside `Framewise/` join the app automatically.

## Ground rules

- Everything runs on the iPhone. No network calls, analytics or accounts.
- No fake intelligence. If a rule can't tell, it says nothing.
- Apple frameworks only, unless there's a strong reason.

## Before you open a pull request

- Run the tests.
- Try your change on a real iPhone, in portrait and landscape.
- Say what you changed and how you tested it.
- Leave your own signing team out of the commit.

## Be kind

Be patient and respectful. Everyone here is giving their free time.
