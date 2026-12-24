import Foundation

/// One instruction, ready to show.
struct Instruction: Sendable, Equatable {
    var kind: CompositionIssueKind
    var direction: GuideDirection
    var basis: AdviceBasis
    /// What to do.
    var headline: String
    /// What was seen that led to it.
    var reason: String
}

/// Turns a measured issue into words. Every sentence maps to one rule in `CompositionEngine`.
enum InstructionWriter {
    static func instruction(for issue: CompositionIssue, subject: CompositionSubject?, isFrontCamera: Bool) -> Instruction {
        let text = words(issue, subject: subject, front: isFrontCamera)
        return Instruction(kind: issue.kind, direction: issue.direction, basis: issue.basis,
                           headline: text.headline, reason: text.reason)
    }

    private static func words(_ issue: CompositionIssue, subject: CompositionSubject?,
                              front: Bool) -> (headline: String, reason: String) {
        let isAnimal = subject?.kind == .animal
        let isGroup = (subject?.count ?? 1) > 1
        let name = isAnimal ? "The animal" : isGroup ? "The group" : "Your subject"
        let slightly = issue.severity < 0.5 ? "slightly " : ""
        let side = issue.direction == .left ? "left" : "right"

        switch issue.kind {
        case .tilted:
            let way = issue.direction == .clockwise ? "clockwise" : "anticlockwise"
            return ("Turn the phone \(way)", "It is about \(Int(issue.degrees.rounded()))° off level.")
        case .faceCropped:
            return (front ? "Raise the phone's view" : "Tilt the camera up", "The top of the face is cut off.")
        case .subjectCropped:
            if front { return ("Step towards the middle", "Part of you is outside the frame.") }
            return ("Point further \(side)", "\(name) is cut off at the \(side) edge.")
        case .tooLarge:
            return (front ? "Hold the phone farther away" : "Step back", "\(front ? "You overflow" : "\(name) overflows") the frame.")
        case .tooSmall:
            return (front ? "Bring the phone closer" : "Move closer",
                    front ? "You look small in the frame." : "\(name) looks small in the frame.")
        case .headroomTight:
            return ("Tilt the camera up slightly", "There is almost no space above the head.")
        case .headroomExcessive:
            return ("Tilt the camera \(slightly)down", "There is a lot of empty space above the head.")
        case .cameraTooHigh:
            return (isAnimal ? "Get down to its level" : "Lower the phone to eye level", "The camera is looking down.")
        case .cameraTooLow:
            return ("Raise the phone to eye level", "The camera is looking up.")
        case .offsetHorizontally:
            let place = isGroup ? "Centring a group balances the frame."
                : "That puts \(front ? "you" : "the subject") on a stronger line."
            return (front ? "Move \(slightly)to your \(side)" : "Point the camera \(slightly)\(side)", place)
        case .offsetVertically:
            let way = issue.direction == .up ? "up" : "down"
            return ("Tilt the camera \(slightly)\(way)", "That puts the subject on a stronger line.")
        }
    }
}
