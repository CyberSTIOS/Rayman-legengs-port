import SpriteKit

class GameScene: SKScene, SKPhysicsContactDelegate {

    enum RaymanActionState {
        case glide      // 1-я анимация: полёт/планирование (волосы как пропеллер/диск над головой)
        case walk       // 2-я анимация: ходьба
        case run        // 3-я анимация: бег (кнопка RUN)
        case windupSpin // 4-я анимация: быстрое вращение левого кулака ("круг с дыркой")
        case longPunch  // длинный выстрел/удар при отпускании атаки
        case comboHit   // 5-я анимация: обычный удар + спин как Crash + подсечка + удар ногой
        case hurt       // реакция на урон
    }

    // Корень персонажа и разнесённые части тела (bez прилипания друг к другу)
    private let rigRoot = SKNode()
    private let headGroup = SKNode()
    private let headNode = SKSpriteNode(color: UIColor(red: 0.96, green: 0.75, blue: 0.48, alpha: 1), size: CGSize(width: 34, height: 28))
    private let hairNode = SKSpriteNode(color: UIColor(red: 0.95, green: 0.58, blue: 0.08, alpha: 1), size: CGSize(width: 44, height: 18))
    private let glideRotorNode = SKSpriteNode(color: UIColor(red: 0.85, green: 0.42, blue: 0.05, alpha: 0.9), size: CGSize(width: 78, height: 10))

    // Торс и красный воротник строго по центру между головой и телом
    private let torsoNode = SKSpriteNode(color: UIColor(red: 0.24, green: 0.11, blue: 0.36, alpha: 1), size: CGSize(width: 28, height: 34))
    private let redCollarNode = SKSpriteNode(color: UIColor(red: 0.82, green: 0.12, blue: 0.10, alpha: 1), size: CGSize(width: 32, height: 12))

    // Разнесённые конечности (кулаки и ноги с увеличенным отступом)
    private let leftFist = SKSpriteNode(color: .white, size: CGSize(width: 18, height: 18))
    private let rightFist = SKSpriteNode(color: .white, size: CGSize(width: 18, height: 18))
    private let spinRingEffect = SKShapeNode(circleOfRadius: 24)
    private let punchBeamNode = SKSpriteNode(color: UIColor.white.withAlphaComponent(0.85), size: CGSize(width: 120, height: 12))

    private let leftFoot = SKSpriteNode(color: UIColor(red: 0.95, green: 0.95, blue: 0.97, alpha: 1), size: CGSize(width: 24, height: 16))
    private let rightFoot = SKSpriteNode(color: UIColor(red: 0.95, green: 0.95, blue: 0.97, alpha: 1), size: CGSize(width: 24, height: 16))

    // HUD и счётчик FPS
    private let fpsLabel = SKLabelNode(fontNamed: "Menlo-Bold")
    private var frameCount = 0
    private var fpsAccumulator: TimeInterval = 0
    private var lastUpdateTime: TimeInterval = 0

    // Состояния движения и боя
    private var currentState: RaymanActionState = .walk
    private var facing: CGFloat = 1.0
    private var moveX: CGFloat = 0
    private var isRunHeld = false
    private var isAttackHeld = false
    private var isGrounded = false
    private var isGliding = false
    private var isBusyAttacking = false
    private var isHurt = false
    private var comboStep = 0

    // Управление 4 пальцами: стик снизу слева, RUN, HIT/COMBO, JUMP/GLIDE
    private var stickTouch: UITouch?
    private var stickOrigin: CGPoint = .zero
    private let stickMaxRadius: CGFloat = 56

    private var runButtonRect: CGRect = .zero
    private var attackButtonRect: CGRect = .zero
    private var jumpButtonRect: CGRect = .zero
    private var runTouch: UITouch?
    private var attackTouch: UITouch?

    private struct PhysicsCategory {
        static let player: UInt32 = 1 << 0
        static let ground: UInt32 = 1 << 1
        static let attackHitbox: UInt32 = 1 << 2
    }

    override func didMove(to view: SKView) {
        backgroundColor = UIColor(red: 0.09, green: 0.10, blue: 0.15, alpha: 1.0)
        physicsWorld.gravity = CGVector(dx: 0, dy: -11.5)
        physicsWorld.contactDelegate = self
        view.isMultipleTouchEnabled = true
        view.preferredFramesPerSecond = 60

        setupArena()
        setupRaymanRig()
        setupControlsHUD()
        setupFPSCounter()
        applyState(.walk, force: true)
    }

    private func setupArena() {
        let floor = SKSpriteNode(color: UIColor(red: 0.22, green: 0.24, blue: 0.30, alpha: 1), size: CGSize(width: size.width * 2, height: 48))
        floor.position = CGPoint(x: size.width, y: 24)
        floor.physicsBody = SKPhysicsBody(rectangleOf: floor.size)
        floor.physicsBody?.isDynamic = false
        floor.physicsBody?.categoryBitMask = PhysicsCategory.ground
        addChild(floor)

        let step1 = SKSpriteNode(color: UIColor(red: 0.16, green: 0.52, blue: 0.58, alpha: 1), size: CGSize(width: 160, height: 24))
        step1.position = CGPoint(x: size.width * 0.42, y: 120)
        step1.physicsBody = SKPhysicsBody(rectangleOf: step1.size)
        step1.physicsBody?.isDynamic = false
        step1.physicsBody?.categoryBitMask = PhysicsCategory.ground
        addChild(step1)

        let step2 = SKSpriteNode(color: UIColor(red: 0.16, green: 0.52, blue: 0.58, alpha: 1), size: CGSize(width: 160, height: 24))
        step2.position = CGPoint(x: size.width * 0.68, y: 195)
        step2.physicsBody = SKPhysicsBody(rectangleOf: step2.size)
        step2.physicsBody?.isDynamic = false
        step2.physicsBody?.categoryBitMask = PhysicsCategory.ground
        addChild(step2)
    }

    private func setupRaymanRig() {
        // Разнесённая композиция: части не приклеены вплотную друг к другу
        torsoNode.position = CGPoint(x: 0, y: 0)
        redCollarNode.position = CGPoint(x: 0, y: 23) // Строго по центру между телом и головой

        headNode.position = CGPoint(x: 4, y: 0)
        hairNode.position = CGPoint(x: -2, y: 22)
        glideRotorNode.position = CGPoint(x: 0, y: 34)
        glideRotorNode.isHidden = true
        headGroup.position = CGPoint(x: 0, y: 48)
        headGroup.addChild(headNode)
        headGroup.addChild(hairNode)
        headGroup.addChild(glideRotorNode)

        leftFist.position = CGPoint(x: -30, y: 6)
        rightFist.position = CGPoint(x: 30, y: 6)

        spinRingEffect.strokeColor = UIColor.white.withAlphaComponent(0.9)
        spinRingEffect.lineWidth = 4
        spinRingEffect.fillColor = .clear
        spinRingEffect.position = CGPoint(x: -30, y: 6)
        spinRingEffect.isHidden = true

        punchBeamNode.anchorPoint = CGPoint(x: 0.0, y: 0.5)
        punchBeamNode.position = CGPoint(x: 24, y: 6)
        punchBeamNode.xScale = 0.01
        punchBeamNode.isHidden = true

        leftFoot.position = CGPoint(x: -18, y: -34)
        rightFoot.position = CGPoint(x: 18, y: -34)

        rigRoot.addChild(torsoNode)
        rigRoot.addChild(redCollarNode)
        rigRoot.addChild(headGroup)
        rigRoot.addChild(leftFist)
        rigRoot.addChild(rightFist)
        rigRoot.addChild(spinRingEffect)
        rigRoot.addChild(punchBeamNode)
        rigRoot.addChild(leftFoot)
        rigRoot.addChild(rightFoot)

        rigRoot.position = CGPoint(x: size.width * 0.22, y: 120)

        let body = SKPhysicsBody(rectangleOf: CGSize(width: 34, height: 68), center: CGPoint(x: 0, y: 8))
        body.allowsRotation = false
        body.friction = 0.15
        body.linearDamping = 0.1
        body.categoryBitMask = PhysicsCategory.player
        body.collisionBitMask = PhysicsCategory.ground
        body.contactTestBitMask = PhysicsCategory.ground
        rigRoot.physicsBody = body

        addChild(rigRoot)
    }

    private func setupControlsHUD() {
        let btnW: CGFloat = 92
        let btnH: CGFloat = 68
        let marginX: CGFloat = 24
        let topRowY: CGFloat = size.height - btnH - 28

        runButtonRect = CGRect(x: marginX, y: topRowY, width: btnW, height: btnH)
        attackButtonRect = CGRect(x: size.width - marginX - btnW * 2 - 14, y: topRowY, width: btnW, height: btnH)
        jumpButtonRect = CGRect(x: size.width - marginX - btnW, y: topRowY, width: btnW, height: btnH)

        let buttons: [(CGRect, String, UIColor)] = [
            (runButtonRect, "RUN", .systemOrange),
            (attackButtonRect, "HIT", .systemRed),
            (jumpButtonRect, "JUMP/GLIDE", .systemCyan)
        ]

        for (rect, title, tint) in buttons {
            let panel = SKShapeNode(rect: rect, cornerRadius: 12)
            panel.fillColor = tint.withAlphaComponent(0.18)
            panel.strokeColor = tint.withAlphaComponent(0.75)
            panel.lineWidth = 2
            panel.zPosition = 100
            addChild(panel)

            let label = SKLabelNode(fontNamed: "AvenirNext-Bold")
            label.text = title
            label.fontSize = 13
            label.fontColor = .white
            label.verticalAlignmentMode = .center
            label.position = CGPoint(x: rect.midX, y: rect.midY)
            label.zPosition = 101
            addChild(label)
        }
    }

    private func setupFPSCounter() {
        fpsLabel.fontSize = 16
        fpsLabel.fontColor = .systemGreen
        fpsLabel.horizontalAlignmentMode = .left
        fpsLabel.verticalAlignmentMode = .top
        fpsLabel.position = CGPoint(x: 24, y: size.height - 14)
        fpsLabel.zPosition = 200
        fpsLabel.text = "FPS: 60"
        addChild(fpsLabel)
    }

    private func resetPartTransforms() {
        let parts: [SKNode] = [torsoNode, redCollarNode, headGroup, headNode, hairNode, glideRotorNode, leftFist, rightFist, leftFoot, rightFoot]
        parts.forEach { $0.removeAllActions() }

        torsoNode.position = CGPoint(x: 0, y: 0)
        torsoNode.zRotation = 0
        redCollarNode.position = CGPoint(x: 0, y: 23)
        redCollarNode.zRotation = 0

        headGroup.position = CGPoint(x: 0, y: 48)
        headGroup.zRotation = 0
        headNode.position = CGPoint(x: 4, y: 0)
        headNode.zRotation = 0
        hairNode.position = CGPoint(x: -2, y: 22)
        hairNode.zRotation = 0
        glideRotorNode.isHidden = true
        glideRotorNode.zRotation = 0

        leftFist.isHidden = false
        leftFist.position = CGPoint(x: -30, y: 6)
        leftFist.zRotation = 0

        rightFist.isHidden = false
        rightFist.position = CGPoint(x: 30, y: 6)
        rightFist.zRotation = 0

        spinRingEffect.isHidden = true
        spinRingEffect.position = CGPoint(x: -30, y: 6)

        punchBeamNode.isHidden = true
        punchBeamNode.xScale = 0.01

        leftFoot.position = CGPoint(x: -18, y: -34)
        leftFoot.zRotation = 0
        rightFoot.position = CGPoint(x: 18, y: -34)
        rightFoot.zRotation = 0
    }

    private func applyState(_ state: RaymanActionState, force: Bool = false) {
        if !force && currentState == state { return }
        currentState = state
        resetPartTransforms()

        switch state {
        case .glide:
            // 1-я анимация: полёт/планирование с вращением волос/диска над головой
            glideRotorNode.isHidden = false
            hairNode.position = CGPoint(x: 0, y: 26)
            let rotorSpin = SKAction.repeatForever(.rotate(byAngle: .pi * 2, duration: 0.09))
            let hairFlutter = SKAction.repeatForever(.sequence([
                .scaleX(to: 1.25, duration: 0.08),
                .scaleX(to: 0.85, duration: 0.08)
            ]))
            glideRotorNode.run(rotorSpin)
            hairNode.run(hairFlutter)

            let floatWave = SKAction.repeatForever(.sequence([
                .moveBy(x: 0, y: 5, duration: 0.25),
                .moveBy(x: 0, y: -5, duration: 0.25)
            ]))
            headGroup.run(floatWave)
            leftFist.run(.repeatForever(.sequence([.moveBy(x: -6, y: 8, duration: 0.2), .moveBy(x: 6, y: -8, duration: 0.2)])))
            rightFist.run(.repeatForever(.sequence([.moveBy(x: 6, y: 10, duration: 0.2), .moveBy(x: -6, y: -10, duration: 0.2)])))

        case .walk:
            // 2-я анимация: плавная ходьба
            let strideA = SKAction.moveBy(x: 16, y: 8, duration: 0.22)
            strideA.timingMode = .easeInEaseOut
            let strideB = SKAction.moveBy(x: -16, y: -4, duration: 0.22)
            strideB.timingMode = .easeInEaseOut
            let footCycleA = SKAction.repeatForever(.sequence([strideA, strideB]))
            let footCycleB = SKAction.repeatForever(.sequence([strideB, strideA]))
            leftFoot.run(footCycleA)
            rightFoot.run(footCycleB)

            let hairWave = SKAction.repeatForever(.sequence([
                .rotate(toAngle: -0.18, duration: 0.22),
                .rotate(toAngle: 0.12, duration: 0.22)
            ]))
            hairNode.run(hairWave)

        case .run:
            // 3-я анимация: быстрый бег при удержании RUN
            torsoNode.zRotation = -0.16
            let fastA = SKAction.moveBy(x: 24, y: 12, duration: 0.12)
            fastA.timingMode = .easeOut
            let fastB = SKAction.moveBy(x: -24, y: -6, duration: 0.12)
            fastB.timingMode = .easeIn
            leftFoot.run(.repeatForever(.sequence([fastA, fastB])))
            rightFoot.run(.repeatForever(.sequence([fastB, fastA])))
            hairNode.run(.repeatForever(.sequence([
                .rotate(toAngle: -0.35, duration: 0.11),
                .rotate(toAngle: -0.05, duration: 0.11)
            ])))

        case .windupSpin:
            // 4-я анимация: сверхбыстрое вращение левого кулака ("круг с дыркой")
            leftFist.isHidden = true
            spinRingEffect.isHidden = false
            spinRingEffect.position = CGPoint(x: 42, y: 10)
            let blurSpin = SKAction.repeatForever(.rotate(byAngle: .pi * 2, duration: 0.045))
            let pulse = SKAction.repeatForever(.sequence([
                .scale(to: 1.15, duration: 0.07),
                .scale(to: 0.9, duration: 0.07)
            ]))
            spinRingEffect.run(blurSpin)
            spinRingEffect.run(pulse)

        case .longPunch:
            // Очень длинный удар при отпускании кнопки атаки
            isBusyAttacking = true
            punchBeamNode.isHidden = false
            punchBeamNode.position = CGPoint(x: 24, y: 10)
            let extend = SKAction.scaleX(to: 2.6, duration: 0.12)
            extend.timingMode = .easeOut
            let retract = SKAction.scaleX(to: 0.01, duration: 0.16)
            retract.timingMode = .easeIn
            punchBeamNode.run(.sequence([
                extend,
                retract,
                .run { [weak self] in
                    self?.punchBeamNode.isHidden = true
                    self?.isBusyAttacking = false
                }
            ]))

        case .comboHit:
            // 5-я анимация: связка обычный удар -> спин как Crash -> подсечка -> удар ногой
            isBusyAttacking = true
            comboStep = (comboStep + 1) % 3

            let punch = SKAction.sequence([
                .moveBy(x: 42, y: 0, duration: 0.08),
                .moveBy(x: -42, y: 0, duration: 0.08)
            ])
            let crashSpin = SKAction.rotate(byAngle: .pi * 4, duration: 0.24)
            let sweepAndKick = SKAction.sequence([
                .moveBy(x: 34, y: -12, duration: 0.09),
                .moveBy(x: 18, y: 24, duration: 0.10),
                .moveBy(x: -52, y: -12, duration: 0.11)
            ])

            let seq: SKAction
            switch comboStep {
            case 1:
                seq = SKAction.sequence([
                    SKAction.run { [weak self] in self?.rightFist.run(punch) },
                    .wait(forDuration: 0.18)
                ])
            case 2:
                seq = SKAction.sequence([
                    crashSpin,
                    .run { [weak self] in self?.rigRoot.zRotation = 0 }
                ])
            default:
                seq = SKAction.sequence([
                    SKAction.run { [weak self] in self?.rightFoot.run(sweepAndKick) },
                    .wait(forDuration: 0.32)
                ])
            }

            rigRoot.run(.sequence([
                seq,
                .run { [weak self] in self?.isBusyAttacking = false }
            ]))

        case .hurt:
            isHurt = true
            let flash = SKAction.repeat(.sequence([
                .fadeAlpha(to: 0.25, duration: 0.06),
                .fadeAlpha(to: 1.0, duration: 0.06)
            ]), count: 4)
            rigRoot.run(.sequence([
                flash,
                .run { [weak self] in self?.isHurt = false }
            ]))
        }
    }

    func triggerHurt(fromX: CGFloat? = nil) {
        guard !isHurt else { return }
        let knockDir: CGFloat = {
            if let srcX = fromX { return srcX > rigRoot.position.x ? -1.0 : 1.0 }
            return -facing
        }()
        rigRoot.physicsBody?.velocity = CGVector(dx: knockDir * 220, dy: 210)
        applyState(.hurt, force: true)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let loc = touch.location(in: self)

            if runButtonRect.contains(loc) {
                runTouch = touch
                isRunHeld = true
            } else if attackButtonRect.contains(loc) {
                attackTouch = touch
                isAttackHeld = true
                applyState(.windupSpin, force: true)
            } else if jumpButtonRect.contains(loc) {
                if isGrounded {
                    isGrounded = false
                    isGliding = false
                    rigRoot.physicsBody?.velocity.dy = 430
                } else if (rigRoot.physicsBody?.velocity.dy ?? 0) < 40 {
                    isGliding = true
                    applyState(.glide, force: true)
                }
            } else if loc.x < size.width * 0.5 && stickTouch == nil {
                stickTouch = touch
                stickOrigin = loc
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = stickTouch, touches.contains(touch) else { return }
        let loc = touch.location(in: self)
        let dx = max(-stickMaxRadius, min(stickMaxRadius, loc.x - stickOrigin.x))
        moveX = dx / stickMaxRadius

        if abs(moveX) > 0.14 {
            facing = moveX > 0 ? 1.0 : -1.0
            rigRoot.xScale = facing
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            if touch == stickTouch {
                stickTouch = nil
                moveX = 0
            }
            if touch == runTouch {
                runTouch = nil
                isRunHeld = false
            }
            if touch == attackTouch {
                attackTouch = nil
                if isAttackHeld {
                    isAttackHeld = false
                    if abs(moveX) > 0.25 {
                        applyState(.comboHit, force: true)
                    } else {
                        applyState(.longPunch, force: true)
                    }
                }
            }
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        touchesEnded(touches, with: event)
    }

    func didBegin(_ contact: SKPhysicsContact) {
        let mask = contact.bodyA.categoryBitMask | contact.bodyB.categoryBitMask
        if mask == (PhysicsCategory.player | PhysicsCategory.ground) {
            isGrounded = true
            isGliding = false
        }
    }

    override func update(_ currentTime: TimeInterval) {
        if lastUpdateTime == 0 { lastUpdateTime = currentTime }
        let dt = min(currentTime - lastUpdateTime, 1.0 / 30.0)
        lastUpdateTime = currentTime

        // Счётчик FPS
        frameCount += 1
        fpsAccumulator += dt
        if fpsAccumulator >= 0.25 {
            let fps = Int(round(Double(frameCount) / fpsAccumulator))
            fpsLabel.text = "FPS: \(fps)"
            fpsLabel.fontColor = fps >= 55 ? .systemGreen : (fps >= 35 ? .systemYellow : .systemRed)
            frameCount = 0
            fpsAccumulator = 0
        }

        guard let body = rigRoot.physicsBody else { return }

        let maxSpeed: CGFloat = isRunHeld ? 340 : 190
        body.velocity.dx = moveX * maxSpeed

        if isGliding && body.velocity.dy < -55 {
            body.velocity.dy = -55
        }

        if isHurt || isBusyAttacking || isAttackHeld { return }

        if isGliding || (!isGrounded && body.velocity.dy < -30 && isGliding) {
            applyState(.glide)
        } else if isRunHeld && abs(moveX) > 0.1 {
            applyState(.run)
        } else {
            applyState(.walk)
        }
    }
}
