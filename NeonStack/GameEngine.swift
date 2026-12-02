import SwiftUI
import UIKit
import QuartzCore

final class NeonStackEngine: NSObject, ObservableObject {

    enum Phase: Equatable {
        case ready
        case playing
        case gameOver
    }

    struct Block: Identifiable, Equatable {
        let id: Int
        var x: CGFloat
        var width: CGFloat
        var level: Int
    }

    struct Burst: Equatable {
        var x: CGFloat
        var level: Int
        var start: CFTimeInterval
    }

    @Published private(set) var phase: Phase = .ready
    @Published private(set) var score = 0
    @Published private(set) var best = UserDefaults.standard.integer(forKey: "neonstack.best")
    @Published private(set) var combo = 0
    @Published private(set) var isNewRecord = false
    @Published private(set) var layoutVersion = 0

    private(set) var blocks: [Block] = []
    private(set) var movingX: CGFloat = 0
    private(set) var movingWidth: CGFloat = 0
    private(set) var camera: CGFloat = 0
    private(set) var burst: Burst?
    private(set) var elapsed: CFTimeInterval = 0

    private(set) var viewSize: CGSize = .zero
    private(set) var fieldWidth: CGFloat = 340
    private(set) var originX: CGFloat = 0
    private(set) var blockHeight: CGFloat = 38

    private var direction: CGFloat = 1
    private var lastTickDate: TimeInterval?
    private var gameOverAt: CFTimeInterval = 0

    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)
    private let mediumHaptic = UIImpactFeedbackGenerator(style: .medium)
    private let errorHaptic = UINotificationFeedbackGenerator()

    private var baseWidth: CGFloat { fieldWidth * 0.62 }
    private var edgeMargin: CGFloat { fieldWidth * 0.055 }

    // MARK: - Layout

    func resize(_ size: CGSize) {
        guard size.width > 1, size.height > 1 else { return }
        guard size != viewSize || blocks.isEmpty else { return }

        viewSize = size
        fieldWidth = min(size.width, 560)
        originX = (size.width - fieldWidth) / 2
        blockHeight = min(58, max(30, fieldWidth * 0.105))

        if blocks.isEmpty {
            resetToReady()
        }
        layoutVersion += 1
    }

    private func resetToReady() {
        let width = baseWidth
        blocks = [Block(id: 0, x: (fieldWidth - width) / 2, width: width, level: 0)]
        movingX = 0
        movingWidth = 0
        camera = 0
        combo = 0
        score = 0
        isNewRecord = false
        burst = nil
        phase = .ready
    }

    // MARK: - Input

    func tap() {
        switch phase {
        case .ready:
            beginRun()
        case .playing:
            placeBlock()
        case .gameOver:
            if CACurrentMediaTime() - gameOverAt > 0.45 {
                beginRun()
            }
        }
    }

    private func beginRun() {
        guard fieldWidth > 0, viewSize.width > 0 else { return }

        let width = baseWidth
        blocks = [Block(id: 0, x: (fieldWidth - width) / 2, width: width, level: 0)]
        score = 0
        combo = 0
        camera = 0
        elapsed = 0
        burst = nil
        isNewRecord = false
        spawnMovingBlock()
        phase = .playing

        lightHaptic.prepare()
        mediumHaptic.prepare()
        errorHaptic.prepare()
    }

    private func spawnMovingBlock() {
        guard let top = blocks.last else { return }

        movingWidth = top.width
        let topCenter = top.x + top.width / 2
        if topCenter > fieldWidth / 2 {
            movingX = edgeMargin
            direction = 1
        } else {
            movingX = fieldWidth - edgeMargin - movingWidth
            direction = -1
        }

        let maxStart = fieldWidth - edgeMargin - movingWidth
        if maxStart < edgeMargin {
            movingX = (fieldWidth - movingWidth) / 2
        }
    }

    private func placeBlock() {
        guard let top = blocks.last, movingWidth > 0 else { return }

        let overlapLeft = max(movingX, top.x)
        let overlapRight = min(movingX + movingWidth, top.x + top.width)
        let overlap = overlapRight - overlapLeft

        guard overlap > 1 else {
            finishRun()
            return
        }

        let tolerance = max(3.5, min(10, movingWidth * 0.06))
        let isPerfect = abs(movingX - top.x) <= tolerance

        let newX = isPerfect ? movingX : overlapLeft
        let newWidth = isPerfect ? movingWidth : overlap
        let level = blocks.count

        if isPerfect {
            combo += 1
            burst = Burst(x: newX + newWidth / 2, level: level, start: elapsed)
            mediumHaptic.impactOccurred()
        } else {
            combo = 0
            lightHaptic.impactOccurred()
        }

        blocks.append(Block(id: level, x: newX, width: newWidth, level: level))
        score += 1
        spawnMovingBlock()
    }

    private func finishRun() {
        phase = .gameOver
        gameOverAt = CACurrentMediaTime()

        if score > best {
            best = score
            UserDefaults.standard.set(best, forKey: "neonstack.best")
            isNewRecord = true
        } else {
            isNewRecord = false
        }

        errorHaptic.notificationOccurred(.error)
    }

    // MARK: - Frame update

    func tick(at date: Date) {
        let now = date.timeIntervalSinceReferenceDate
        let delta = lastTickDate.map { now - $0 } ?? 0
        lastTickDate = now

        guard phase == .playing else { return }
        let clamped = min(max(delta, 0), 1.0 / 20.0)
        guard clamped > 0 else { return }
        update(delta: clamped)
    }

    private func update(delta: Double) {
        let dt = CGFloat(delta)
        elapsed += delta

        let speed = fieldWidth * (0.30 + 0.008 * CGFloat(min(score, 80)))
        movingX += direction * speed * dt

        let minX = edgeMargin
        let maxX = fieldWidth - edgeMargin - movingWidth
        if movingX <= minX {
            movingX = minX
            direction = 1
        } else if movingX >= maxX {
            movingX = maxX
            direction = -1
        }

        let target = max(0, CGFloat(blocks.count) * blockHeight - viewSize.height * 0.25)
        camera += (target - camera) * min(1, dt * 10)
    }
}
