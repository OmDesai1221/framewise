# Development status

Updated 25 December 2026, version 0.1 (milestone 1).

**Stages:** Planned > Implemented > Compiles > Tested in simulator > Tested on device > Completed

| Module | Status | What exists |
|---|---|---|
| Project foundation | Runs on device; checklist not finished | Project, navigation, settings, storage |
| Live camera | Runs on device; checklist not finished | Preview, front/rear, lenses, torch, capture, interruptions |
| Vision detection | Runs on device; checklist not finished | People, faces, cats and dogs, prominent object |
| Composition intelligence | Runs on device; logic unit-tested | Tilt, cropping, headroom, size, placement, camera angle, groups |
| Pose coach | Planned | |
| Scene discovery | Planned | |
| Lighting analysis | Planned | |
| Camera controls | Partly implemented | Lens selection only. No focus, exposure, zoom gesture or timer |
| Photo scoring | Planned | |
| Photo Studio | Partly implemented | View, share, save to Photos, delete. No editing, favourites or comparison |
| Testing and optimisation | Started | Below |

Discover and Pose Coach have no tab yet. They appear when they work.

## Checks performed so far

| Check | Result |
|---|---|
| Coaching, geometry, tracking and photo storage compiled with Swift 6.0.3 on Linux | Passed |
| 50 unit tests for that code | 50 passed |
| Camera, Vision and interface code type-checked against hand-written stand-ins for Apple's frameworks | Passed. Finds mistakes in our code, not mismatches with the real SDK |
| App built in Xcode with the iOS 27 SDK | Passed, no code warnings or errors |
| Installed over Wi-Fi and opened on an iPhone 12 Pro, iOS 27.2.1 | Runs. Live coaching works and reaches "Good framing" |
| Unit tests in the Simulator | Run automatically on GitHub. See the Tests badge in the README |
| The checklist below | **Not done** |

## Milestone 1 device checklist

Camera
- [ ] First launch asks for the camera and the preview appears
- [ ] Denying the camera shows an explanation and an Open Settings button
- [ ] Front/rear switch works, and there is no torch button on the front camera
- [ ] 0.5×, 1× and 2× change the view, starting at 1×
- [ ] Torch turns on and off
- [ ] A photo appears in Studio, upright, in portrait and both landscape directions
- [ ] The saved photo shows the same framing as the preview
- [ ] Leaving the app and returning restarts the camera
- [ ] Works in airplane mode

Guidance
- [ ] The frame follows one person, then two, in portrait and landscape
- [ ] Tilting by about 5° asks for the correct turn, and it clears once level
- [ ] With a person near the left edge, the arrow moves them the right way (rear and front)
- [ ] Too much space above the head says to tilt down
- [ ] An empty wall says "Looking for a subject", never "Good framing"
- [ ] Instructions don't flicker, and one you ignore goes quiet

Performance (note the numbers)
- [ ] 10 minutes of camera use: does the phone get hot? How much battery?
- [ ] Memory in Xcode's Debug navigator, at the start and after 10 minutes

## Next

Milestone 2 finishes Phases 2 and 3: negative space, edge balance, orientation advice, the remaining overlays, tuning from your test results, and a LiDAR distance trial. Pose Coach follows.
