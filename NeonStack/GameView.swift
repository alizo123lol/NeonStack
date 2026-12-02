import SwiftUI

struct GameView: View {
    @StateObject private var engine = NeonStackEngine()

    var body: some View {
        GeometryReader { geo in
            ZStack {
                background

                TimelineView(.animation(paused: engine.phase != .playing)) { timeline in
                    Canvas { context, size in
                        engine.tick(at: timeline.date)
                        SceneRenderer(engine: engine).draw(&context, size: size)
                    }
                    .id(engine.layoutVersion)
                }
                .allowsHitTesting(false)

                hud
            }
            .contentShape(Rectangle())
            .onTapGesture { engine.tap() }
            .onAppear {
                engine.resize(geo.size)
            }
            .onChange(of: geo.size) { newSize in
                engine.resize(newSize)
            }
        }
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
    }

    // MARK: - Background

    private var background: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.015, green: 0.02, blue: 0.075),
                    Color(red: 0.05, green: 0.025, blue: 0.145)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            RadialGradient(
                colors: [
                    Color(red: 0.10, green: 0.42, blue: 0.95).opacity(0.24),
                    Color.clear
                ],
                center: UnitPoint(x: 0.5, y: 0.40),
                startRadius: 8,
                endRadius: 540
            )
            .blendMode(.screen)
        }
        .ignoresSafeArea()
    }

    // MARK: - HUD

    private var hud: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                scoreView
                Spacer(minLength: 12)
                bestView
            }
            .padding(.horizontal, 22)
            .padding(.top, 14)

            Spacer()

            if engine.phase == .playing && engine.score == 0 {
                Text("轻点屏幕，叠放方块")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.5))
                    .padding(.bottom, 46)
                    .transition(.opacity)
            }

            if engine.phase != .playing {
                phaseCard
                    .padding(.horizontal, 24)
                    .padding(.bottom, 52)
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: engine.phase)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: engine.combo)
    }

    private var scoreView: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("\(engine.score)")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(red: 0.55, green: 0.98, blue: 1.0),
                                Color(red: 0.78, green: 0.55, blue: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .shadow(color: Color(red: 0.3, green: 0.8, blue: 1.0).opacity(0.6), radius: 14)

                Text("层")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.55))
                    .padding(.bottom, 6)
            }

            if engine.combo >= 2 {
                Text("完美 ×\(engine.combo)")
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(
                        Capsule().fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 1.0, green: 0.42, blue: 0.85).opacity(0.65),
                                    Color(red: 0.62, green: 0.38, blue: 1.0).opacity(0.65)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    )
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
                    .shadow(color: Color(red: 1.0, green: 0.4, blue: 0.85).opacity(0.5), radius: 10)
                    .transition(.scale.combined(with: .opacity))
            }
        }
    }

    private var bestView: some View {
        VStack(alignment: .trailing, spacing: 3) {
            Text("BEST")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .tracking(2.5)
                .foregroundStyle(Color.white.opacity(0.4))

            Text("\(engine.best)")
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color.white.opacity(0.82))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                )
        )
    }

    private var phaseCard: some View {
        VStack(spacing: 12) {
            if engine.phase == .ready {
                Text("霓虹叠塔")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(red: 0.5, green: 0.98, blue: 1.0),
                                Color(red: 1.0, green: 0.5, blue: 0.92)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: Color(red: 0.3, green: 0.85, blue: 1.0).opacity(0.5), radius: 16)

                Text("NEON STACK")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(5)
                    .foregroundStyle(Color.white.opacity(0.45))

                Text("点击屏幕叠放方块\n完美对齐可以保住宽度")
                    .font(.system(size: 13.5, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .lineSpacing(5)
                    .padding(.top, 2)

                StartPill(title: "点按开始")
            } else {
                Text("塔 倒 了")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(red: 1.0, green: 0.45, blue: 0.6),
                                Color(red: 1.0, green: 0.75, blue: 0.4)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: Color(red: 1.0, green: 0.4, blue: 0.6).opacity(0.45), radius: 14)

                HStack(spacing: 18) {
                    statBlock(value: "\(engine.score)", label: "本局")
                    Rectangle()
                        .fill(Color.white.opacity(0.12))
                        .frame(width: 1, height: 30)
                    statBlock(value: "\(engine.best)", label: "最高")
                }
                .padding(.top, 4)

                if engine.isNewRecord {
                    Text("新纪录 ✦")
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.5))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color(red: 1.0, green: 0.7, blue: 0.3).opacity(0.16)))
                }

                StartPill(title: "点按重新开始")
            }
        }
        .padding(.horizontal, 30)
        .padding(.vertical, 26)
        .frame(maxWidth: 380)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .fill(Color(red: 0.03, green: 0.04, blue: 0.11).opacity(0.6))
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color(red: 0.3, green: 0.9, blue: 1.0).opacity(0.5),
                            Color(red: 0.75, green: 0.4, blue: 1.0).opacity(0.3)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(0.45), radius: 30, x: 0, y: 16)
    }

    private func statBlock(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
            Text(label)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .tracking(2)
                .foregroundStyle(Color.white.opacity(0.45))
        }
        .frame(minWidth: 64)
    }

}

private struct StartPill: View {
    let title: String
    @State private var pulsing = false

    var body: some View {
        Text(title)
            .font(.system(size: 15, weight: .heavy, design: .rounded))
            .foregroundStyle(Color(red: 0.04, green: 0.05, blue: 0.12))
            .padding(.horizontal, 26)
            .padding(.vertical, 12)
            .background(Capsule().fill(Color.white.opacity(0.92)))
            .scaleEffect(pulsing ? 1.03 : 1.0)
            .opacity(pulsing ? 0.85 : 1.0)
            .padding(.top, 8)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                    pulsing = true
                }
            }
    }
}

// MARK: - Scene rendering

private struct SceneRenderer {
    let engine: NeonStackEngine

    func draw(_ ctx: inout GraphicsContext, size: CGSize) {
        drawStars(&ctx, size: size)

        let originX = engine.originX
        let fieldW = engine.fieldWidth
        let h = engine.blockHeight
        let anchorY = size.height * 0.80 + engine.camera

        drawGround(&ctx, originX: originX, fieldW: fieldW, y: anchorY)

        for block in engine.blocks {
            let rect = CGRect(
                x: originX + block.x,
                y: anchorY - CGFloat(block.level + 1) * h,
                width: block.width,
                height: h
            )
            drawBlock(&ctx, rect: rect, color: color(for: block.level), alpha: 1.0)
        }

        if engine.phase != .ready, engine.movingWidth > 0 {
            let level = engine.blocks.count
            let rect = CGRect(
                x: originX + engine.movingX,
                y: anchorY - CGFloat(level + 1) * h,
                width: engine.movingWidth,
                height: h
            )
            let pulse = 0.82 + 0.18 * sin(engine.elapsed * 7)
            drawBlock(&ctx, rect: rect, color: color(for: level), alpha: pulse)
        }

        if engine.phase == .playing {
            drawBurst(&ctx, originX: originX, anchorY: anchorY, h: h)
        }
    }

    private func drawStars(_ ctx: inout GraphicsContext, size: CGSize) {
        for index in 0..<64 {
            let fx = CGFloat(fract(sin(Double(index) * 127.1 + 311.7) * 43758.5453))
            let fy = CGFloat(fract(sin(Double(index) * 269.5 + 183.3) * 43758.5453))
            let jitter = fract(sin(Double(index) * 419.2 + 57.3) * 43758.5453)
            let twinkle = sin(engine.elapsed * (1.2 + Double(index % 5) * 0.4) + Double(index))
            let radius = 0.9 + CGFloat(jitter) * 1.5
            let point = CGPoint(x: fx * size.width, y: fy * size.height)
            let alpha = 0.10 + 0.22 * max(0, twinkle)

            ctx.fill(
                Path(ellipseIn: CGRect(x: point.x, y: point.y, width: radius, height: radius)),
                with: .color(Color.white.opacity(alpha))
            )
        }
    }

    private func drawGround(_ ctx: inout GraphicsContext, originX: CGFloat, fieldW: CGFloat, y: CGFloat) {
        let rect = CGRect(x: originX + fieldW * 0.05, y: y - 9, width: fieldW * 0.9, height: 18)
        ctx.fill(
            Path(ellipseIn: rect),
            with: .radialGradient(
                Gradient(colors: [
                    Color(red: 0.35, green: 0.9, blue: 1.0).opacity(0.30),
                    Color.clear
                ]),
                center: CGPoint(x: rect.midX, y: rect.midY),
                startRadius: 2,
                endRadius: fieldW * 0.42
            )
        )
    }

    private func drawBlock(_ ctx: inout GraphicsContext, rect: CGRect, color: Color, alpha: Double) {
        guard rect.width > 0.8, rect.height > 1 else { return }

        let radius = max(2.5, min(9, rect.height * 0.24))
        let path = Path(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: radius, style: .continuous)

        var glow = ctx
        glow.addFilter(.shadow(color: color.opacity(0.6 * alpha), radius: 10))
        glow.fill(
            path,
            with: .linearGradient(
                Gradient(colors: [
                    color.opacity(0.98 * alpha),
                    color.opacity(0.55 * alpha)
                ]),
                startPoint: CGPoint(x: rect.minX, y: rect.minY),
                endPoint: CGPoint(x: rect.maxX, y: rect.maxY)
            )
        )

        if rect.width > 14 {
            let rim = CGRect(
                x: rect.minX + 5,
                y: rect.minY + 3.5,
                width: rect.width - 10,
                height: 1.8
            )
            ctx.fill(
                Path(roundedRect: rim, cornerRadius: 0.9),
                with: .color(Color.white.opacity(0.5 * alpha))
            )
        }
    }

    private func drawBurst(_ ctx: inout GraphicsContext, originX: CGFloat, anchorY: CGFloat, h: CGFloat) {
        guard let burst = engine.burst else { return }
        let age = engine.elapsed - burst.start
        guard age >= 0, age < 0.5 else { return }

        let progress = CGFloat(age / 0.5)
        let center = CGPoint(
            x: originX + burst.x,
            y: anchorY - (CGFloat(burst.level) + 0.5) * h
        )

        for ring in 0..<2 {
            let radius = 12 + progress * (58 + CGFloat(ring) * 30)
            let alpha = Double((1 - progress) * (ring == 0 ? 0.75 : 0.35))
            let path = Path(ellipseIn: CGRect(
                x: center.x - radius,
                y: center.y - radius,
                width: radius * 2,
                height: radius * 2
            ))
            ctx.stroke(
                path,
                with: .color(Color(red: 0.6, green: 0.98, blue: 1.0).opacity(alpha)),
                lineWidth: 2 - CGFloat(ring) * 0.7
            )
        }
    }

    private func color(for level: Int) -> Color {
        let hue = (0.52 + Double(level) * 0.035).truncatingRemainder(dividingBy: 1.0)
        return Color(hue: hue, saturation: 0.85, brightness: 1.0)
    }

    private func fract(_ value: Double) -> Double {
        value - floor(value)
    }
}
