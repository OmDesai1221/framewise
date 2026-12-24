# Framewise: feasibility and architecture

## 1. Feasibility

**Verdict: feasible on an iPhone 12 Pro, offline and free.** Almost everything can use detectors that ship inside iOS, so nothing needs downloading. The weak spots are taste and scene meaning, covered in section 4.

| Constraint | Assessment |
|---|---|
| iPhone 12 Pro (A14) | Runs every Vision request planned here. Heat during long sessions is the real limit, so frames are sampled and analysis slows as the phone warms. |
| iOS version | Needs iOS 17 or newer. The 12 Pro also runs iOS 27. |
| Apple Intelligence | Needs an iPhone 15 Pro or newer. Framewise can't use Apple's on-device language model, so its wording is rule-based. |
| MacBook Air M2, 8 GB | Enough for this project. Run on the iPhone, not the Simulator: the Simulator has no camera and uses a lot of memory. |
| Xcode | Xcode 16 or newer opens the project. Xcode 27 needs macOS 26.6 or later. |
| Free signing | Camera, motion, Vision and Photos need no paid entitlement. Apps expire after 7 days. See INSTALL.md. |

Speed, memory and battery figures are deliberately missing. They have not been measured on a phone yet (see STATUS.md).

## 2. Architecture

```
AVCaptureSession ──► preview layer (full frame rate, never waits)
       │
       ├──► FrameProcessor ──► VisionService ──► SubjectAssembler
       │     drops most frames     faces, bodies, animals, prominent object
       │                                   │
Core Motion ─► MotionService ─► CameraModel ◄┘   (main thread)
               tilt, angle, hold    │
                      SubjectTracker ─► CompositionEngine ─► PhotographyCoach ─► CoachBanner
                       smooths            measures              picks one          shows it
```

| Folder | Holds | Status |
|---|---|---|
| `App/` | Entry point, navigation, theme | Built |
| `Camera/` | Session, capture, frame sampling, motion, camera screen | Built |
| `Vision/` | Detection, joining faces to bodies, smoothing | Built |
| `Composition/` | Placement, headroom, size, cropping, tilt, camera angle | Built |
| `Coach/` | Ranking, timing, wording, banner | Built |
| `Core/` | Orientation maths, coordinates, analysis rate | Built |
| `Gallery/` | Photo storage, Studio grid and detail | Built (review only) |
| `Settings/` | Preferences, privacy, method | Built |
| `Pose/`, `SceneDiscovery/`, `Lighting/`, `PhotoAnalysis/`, `PhotoStudio/` | Later phases | Not created yet |

### Decisions worth knowing

- **The preview shows the whole 4:3 frame.** Filling the screen would crop the sides, and the coach would then judge a frame you couldn't see.
- **Level comes from gravity, not from finding a horizon in the image.** It works indoors, at night and when no horizon is visible.
- **The interface stays in portrait and the content turns**, like Apple's Camera. Detection, advice and saved photos all follow how the phone is held.
- **Advice logic doesn't import Apple UI or camera frameworks.** It can be tested without a phone.
- **The project uses Xcode's folder-synced groups.** New milestone files dropped into `Framewise/` join the app with no project editing.
- **No external packages.**

## 3. Frameworks and models by feature

Every model below is built into iOS, runs locally, adds nothing to the app's size, and is covered by Apple's SDK licence.

| Feature | API | Purpose and limits |
|---|---|---|
| People, faces | `VNDetectHumanRectanglesRequest`, `VNDetectFaceRectanglesRequest` | Boxes only, no identity. Weak on people seen from behind, tiny or heavily covered. |
| Animals | `VNRecognizeAnimalsRequest` | Cats and dogs only. |
| Objects | `VNGenerateObjectnessBasedSaliencyImageRequest` | Finds what stands out, not what it is. |
| Scene type (Phase 5) | `VNClassifyImageRequest` | Labels such as food, building, sky or indoor. No custom model needed. |
| Pose (Phase 4) | `VNDetectHumanBodyPoseRequest`, `VNDetectFaceLandmarksRequest` | Joint positions and head angle. Loose clothing and crossed limbs reduce accuracy. |
| Separation (Phase 3/5) | `VNGenerateForegroundInstanceMaskRequest` | Too heavy to run constantly. Use it occasionally or after capture. |
| Symmetry, patterns, lines (Phase 5) | `VNDetectContoursRequest`, Core Image | Heuristics, shown only when strong. |
| Exposure, sharpness (Phase 7) | Core Image histograms, camera metadata | Measurable. |
| Editing (Phase 8) | Core Image on Metal | Edits stored as a recipe. The original is untouched. |

No third-party Core ML model is planned. One would be added only if built-in classification proves too coarse in real use.

## 4. Limits, and what we do instead

| Request | Problem | Alternative |
|---|---|---|
| "The background is distracting" | Subjective, with no reliable detector | Measure clutter around the subject and say "busy background" only when it is extreme |
| "Relax your shoulders" | Vision sees joints, not tension | Compare shoulder height with the neck, and phrase it as a suggestion |
| "Move towards natural light" | A camera can't tell a window from a lamp | Compare brightness across the face and say which side is brighter |
| Naming any object | Built-in labels are broad | Use a label only at high confidence, otherwise "object" |
| Reflections | Easily confused with symmetry | Suggest only when symmetry and a water or glass label agree |
| Discovering the surroundings | Only the current view is visible | Say so, and invite the user to pan slowly |
| Night mode | Apple gives third-party apps no Night mode control | Low-light warning and steadiness advice |
| Overall photo score | No objective aesthetic number exists | Per-category scores with visible criteria |

**Untapped advantage:** the 12 Pro has LiDAR. It could give real subject distance, making "move closer" and background separation measurable. The trade-off is that iOS exposes it through a separate camera tied to the 1× lens, so it can't run with seamless 0.5×/2× switching. Worth a trial in Phase 3.
