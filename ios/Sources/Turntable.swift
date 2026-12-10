import SwiftUI
import UIKit

// MARK: - Turntable

/// The player's artwork as a turntable seen from above: a photographed
/// record on a platter rendered in Blender, with the tonearm (the assets and
/// the scripts that made them come from the Saga app's Design/ folder).
/// Light and shade stay still, as a room's would: the vinyl's photo doesn't
/// turn; the wear on its surface and the plain saffron label turn under that
/// light.
///
/// The stylus sits where the listener is: the lecture is one side of the
/// record, from the lead-in to the run-out, so the arm creeps inward as it
/// plays and jumps when they seek. Pausing lifts the arm in place.
///
/// The record spins up and coasts down like a real one. Turning it with a
/// finger scrubs (one revolution is 30 seconds, clockwise forward); a tap
/// plays or pauses.
struct Turntable: View {
    let glow: Color
    /// The record's diameter in points.
    let diameter: CGFloat
    let isPlaying: Bool
    /// Read, not observed: only the tonearm follows its ticks.
    let clock: PlaybackClock
    let seek: (Double) -> Void
    let togglePlay: () -> Void

    // The render's canvas, in record radii (see turntable.py).
    private static let x0 = -1.10, x1 = 1.52, y0 = -1.10, y1 = 1.34
    static var width: CGFloat { x1 - x0 }
    static var height: CGFloat { y1 - y0 }
    /// How far the record's centre sits left of the canvas's, in record radii:
    /// the arm makes the canvas wider on the right.
    static var centreShift: CGFloat { (x0 + x1) / 2 }
    /// The canvas's reach either side of the record's centre, in record radii,
    /// when the record stands in the middle of the screen.
    static var halfReach: CGFloat { max(-x0, x1) }
    private static let pivot = CGPoint(x: 1.30, y: 0.86)
    private static let stylusRest = CGPoint(x: 1.1745, y: -0.4798)
    /// The grooved band: the lead-in and the run-out, in record radii.
    fileprivate static let leadIn = 0.965, runOut = 0.42
    /// Half the side of the dots layer, in record radii.
    private static let platterRadius: CGFloat = 1.07
    /// Where the label ends, in record radii.
    private static let labelRadius: CGFloat = 0.345
    /// Seconds of audio per full turn under the finger.
    private static let secondsPerTurn: Double = 30
    /// The record's speed, degrees per second: a calm 10 rpm. A real 33⅓
    /// reads as a blur at this size.
    static let playSpeed: Double = 60

    @State private var spin = Spin()
    /// Keeps the timeline running while the record coasts to a stop.
    @State private var coasting = false
    @State private var dragTurn: Double = 0
    @State private var lastFingerAngle: Double?
    @State private var scrubStart: Double = 0
    @State private var isScrubbing = false
    @State private var lastTick = 0
    @State private var haptics = UISelectionFeedbackGenerator()

    private var scale: CGFloat { diameter / 2 }
    private var canvas: CGSize { CGSize(width: Self.width * scale, height: Self.height * scale) }
    /// A point in record radii (y up) to the canvas (y down).
    private func place(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: (x - Self.x0) * scale, y: (Self.y1 - y) * scale)
    }

    var body: some View {
        let centre = place(0, 0)
        // Built once per body, not on every frame of the timeline.
        let label = self.label
        ZStack(alignment: .topLeading) {
            Image("TurntablePlatter").resizable()
                .shadow(color: glow.opacity(0.4), radius: 36, y: 16)
                .shadow(color: .black.opacity(0.55), radius: 12, y: 8)

            TimelineView(.animation(minimumInterval: 1 / 60, paused: !(isPlaying || coasting) || isScrubbing)) { context in
                let angle = spin.angle(at: context.date, running: isPlaying && !isScrubbing) + dragTurn
                ZStack {
                    // The platter's strobe dots, turning with the record.
                    Image("TurntableDots").resizable()
                        .rotationEffect(.degrees(angle))
                    // The vinyl and the room's light on it stay still: grooves
                    // look alike all round, and the light doesn't turn.
                    Image("TurntableRecord").resizable()
                        .frame(width: diameter, height: diameter)
                    // What turns is the wear on its surface — scratches, dust,
                    // the run-out etching — seen only where that light falls,
                    // so it glints passing through the sheen.
                    Image("TurntableWear").resizable()
                        .frame(width: diameter, height: diameter)
                        .rotationEffect(.degrees(angle))
                        .mask {
                            Image("TurntableLight").resizable()
                                .frame(width: diameter, height: diameter)
                        }
                    label
                        .rotationEffect(.degrees(angle))
                }
            }
            .frame(width: diameter * Self.platterRadius, height: diameter * Self.platterRadius)
            .position(centre)

            // The paper's light and shade, laid over the turning label.
            Image("TurntableLabel").resizable()
                .blendMode(.multiply)
                .allowsHitTesting(false)

            Image("TurntableSpindle").resizable()
                .allowsHitTesting(false)

            Image("TurntableBase").resizable()
                .shadow(color: .black.opacity(0.5), radius: 8, x: -3, y: 8)
                .allowsHitTesting(false)

            Tonearm(clock: clock, isDown: isPlaying || isScrubbing,
                    scrubTarget: isScrubbing ? scrubTarget : nil,
                    pivot: UnitPoint(x: place(Self.pivot.x, Self.pivot.y).x / canvas.width,
                                     y: place(Self.pivot.x, Self.pivot.y).y / canvas.height))
                .allowsHitTesting(false)

            if isScrubbing {
                scrubLabel.position(x: centre.x, y: centre.y + diameter * 0.3)
            }
        }
        .frame(width: canvas.width, height: canvas.height)
        .overlay(alignment: .topLeading) {
            // The record is what turns under the finger.
            Circle().fill(.clear)
                .contentShape(Circle())
                .frame(width: diameter, height: diameter)
                .position(centre)
                .gesture(turn)
        }
        .onChange(of: isPlaying) { _, playing in
            guard !playing else { return }
            coasting = true
            Task {
                try? await Task.sleep(for: .seconds(2))
                if !isPlaying { coasting = false }
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: Label

    /// The record's label: the same for every lecture, the ISKCON emblem in
    /// its terracotta on cream paper, turning with the record, under the same
    /// light as the vinyl. (Never the topic's cover: without one that is the
    /// lecturer's photo, and a teacher's face shouldn't spin.)
    private var label: some View {
        let labelSize = diameter * Self.labelRadius
        return Circle().fill(Self.labelPaper)
            .frame(width: labelSize, height: labelSize)
            .overlay {
                Circle().strokeBorder(Self.labelInk.opacity(0.5), lineWidth: 1)
                    .padding(labelSize * 0.06)
            }
            .overlay {
                Image("IskconLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: labelSize * 0.54)
                    // The spindle comes through between the lotus and the
                    // name, clear of the tulasi leaf.
                    .offset(y: -labelSize * 0.1)
            }
            .overlay {
                Circle().fill(RadialGradient(colors: [.white.opacity(0.1), .clear, .black.opacity(0.25)],
                                             center: UnitPoint(x: 0.35, y: 0.3),
                                             startRadius: 0, endRadius: labelSize * 0.7))
            }
            .overlay { Circle().strokeBorder(.black.opacity(0.45), lineWidth: 1.5) }
    }

    /// The label's paper and the emblem's own terracotta.
    private static let labelPaper = Palette.rgb(0xF2E8D5)
    private static let labelInk = Palette.rgb(0xB74233)

    // MARK: Tonearm

    /// The arm over the listener's place in the lecture, playing or paused.
    /// Its own view, so the clock's ticks redraw only the arm.
    private struct Tonearm: View {
        @ObservedObject var clock: PlaybackClock
        /// The stylus is in the groove (playing or being scrubbed); otherwise
        /// the cue lever holds it just above.
        let isDown: Bool
        /// Where the finger has the record, while scrubbing.
        let scrubTarget: Double?
        let pivot: UnitPoint

        var body: some View {
            Image("TurntableArm").resizable()
                // Lifted, it floats a little higher over the record.
                .shadow(color: .black.opacity(isDown ? 0.6 : 0.45),
                        radius: isDown ? 5 : 9, x: isDown ? -4 : -9, y: isDown ? 8 : 16)
                .rotationEffect(.degrees(angle), anchor: pivot)
                .animation(.easeInOut(duration: 0.5), value: isDown)
                .animation(scrubTarget != nil ? .linear(duration: 0.08) : .spring(duration: 0.9, bounce: 0.05),
                           value: angle)
        }

        private var angle: Double {
            guard clock.duration > 0 else { return 0 }
            let fraction = min(max((scrubTarget ?? clock.currentTime) / clock.duration, 0), 1)
            return Turntable.armAngle(forRadius: Turntable.leadIn - fraction * (Turntable.leadIn - Turntable.runOut))
        }
    }

    /// The swing (degrees, clockwise on screen) that puts the stylus at a
    /// radius of the record.
    fileprivate static func armAngle(forRadius r: Double) -> Double {
        let p = pivot, s = stylusRest
        let v = CGPoint(x: s.x - p.x, y: s.y - p.y)
        let arm = hypot(v.x, v.y), dist = hypot(p.x, p.y)
        let k = (r * r - dist * dist - arm * arm) / (2 * arm * dist)
        let alpha = atan2(p.y, p.x), rest = atan2(v.y, v.x)
        let spread = acos(min(max(k, -1), 1))
        // Of the two places the circles cross, the one nearer the rest.
        let candidates = [alpha + spread, alpha - spread].map { a -> Double in
            var d = a - rest
            while d > .pi { d -= 2 * .pi }
            while d < -.pi { d += 2 * .pi }
            return d
        }
        let turn = candidates.min(by: { abs($0) < abs($1) }) ?? 0
        // Counter-clockwise in record space (y up) is clockwise on screen.
        return -turn * 180 / .pi
    }

    // MARK: Scrubbing

    private var scrubTarget: Double {
        min(max(scrubStart + dragTurn / 360 * Self.secondsPerTurn, 0), clock.duration)
    }

    private var scrubLabel: some View {
        let delta = scrubTarget - scrubStart
        return VStack(spacing: 2) {
            Text(formatTime(scrubTarget))
                .font(.app(.title3, weight: .bold).monospacedDigit())
            Text("\(delta < 0 ? "−" : "+")\(formatTime(abs(delta)))")
                .font(.app(.caption, weight: .semibold).monospacedDigit())
                .foregroundStyle(Palette.accent)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.black.opacity(0.72), in: Capsule())
        .allowsHitTesting(false)
    }

    private var turn: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let dx = value.location.x - diameter / 2, dy = value.location.y - diameter / 2
                // Near the spindle the angle jumps about.
                guard hypot(dx, dy) > diameter * 0.08 else { return }
                let fingerAngle = atan2(dy, dx) * 180 / .pi
                if let last = lastFingerAngle {
                    var delta = fingerAngle - last
                    if delta > 180 { delta -= 360 } else if delta < -180 { delta += 360 }
                    if !isScrubbing, abs(dragTurn + delta) > 4 {
                        isScrubbing = true
                        scrubStart = clock.currentTime
                        haptics.prepare()
                    }
                    dragTurn += delta
                    if isScrubbing {
                        // A tick every five seconds of audio.
                        let tick = Int((dragTurn / 360 * Self.secondsPerTurn / 5).rounded(.towardZero))
                        if tick != lastTick { lastTick = tick; haptics.selectionChanged() }
                    }
                }
                lastFingerAngle = fingerAngle
            }
            .onEnded { _ in
                if isScrubbing {
                    seek(min(scrubTarget, max(clock.duration - 1, 0)))
                } else {
                    togglePlay()
                }
                spin.hold(adding: dragTurn)
                dragTurn = 0
                lastFingerAngle = nil
                lastTick = 0
                isScrubbing = false
            }
    }

    /// The record's own turn, advanced by the timeline each frame and kept
    /// outside SwiftUI state. Its speed eases toward `playSpeed` when playing and
    /// toward a stop when not, as a platter's weight would.
    private final class Spin {
        private(set) var angle: Double = 0
        private var speed: Double = 0
        private var last: Date?

        func angle(at date: Date, running: Bool) -> Double {
            if let last {
                // After a pause the timeline resumes late; don't jump.
                let dt = min(date.timeIntervalSince(last), 1.0 / 30)
                let target = running ? Turntable.playSpeed : 0
                speed += (target - speed) * min(1, dt * (running ? 2.2 : 1.6))
                if !running, speed < 1 { speed = 0 }
                angle += speed * dt
            }
            last = date
            return angle
        }

        /// The finger stopped the record and turned it by this much.
        func hold(adding turn: Double) {
            angle += turn
            speed = 0
        }
    }
}

