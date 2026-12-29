import SwiftUI
import SceneKit
import simd

// A small articulated mannequin. Model axes: +X forward, +Y up, Z across.
private typealias V3 = SIMD3<Float>
@MainActor final class PrayerRig {
    let scene = SCNScene()
    let camera = SCNNode()
    let body = SCNNode()
    private var parts: [SCNNode] = []
    private var slot = 0
    private var current: Pose = .stand
    private var target: Pose = .stand
    private var path: [Pose] = []
    private var clock: CADisplayLink?
    private var start: CFTimeInterval = 0
    private let colors: [UIColor] = [
        UIColor(red:0.91,green:0.75,blue:0.49,alpha:1),
        UIColor(red:0.92,green:0.89,blue:0.78,alpha:1),
        UIColor(red:0.16,green:0.38,blue:0.32,alpha:1),
        UIColor(red:0.06,green:0.23,blue:0.19,alpha:1)
    ]
    init() {
        let root = scene.rootNode
        root.addChildNode(body)
        let lens = SCNCamera()
        lens.usesOrthographicProjection = true
        lens.orthographicScale = 2.26
        camera.camera = lens
        camera.simdPosition = V3(2.1,2.1,5.5)
        camera.look(at:SCNVector3(0,0.87,0))
        root.addChildNode(camera)
        for (i,p) in [V3(2,5,4),V3(-3,4,-3),V3(0,4,0)].enumerated() {
            let node = SCNNode()
            let light = SCNLight()
            light.type = i == 2 ? .ambient : .directional
            light.intensity = [850,480,380][i]
            node.light = light; node.simdPosition = p; node.look(at:SCNVector3Zero)
            root.addChildNode(node)
        }
        for i in 0...2 {
            let rug = SCNBox(width:2.33-CGFloat(i)*0.065,height:0.008,length:0.99-CGFloat(i)*0.065,chamferRadius:0.004)
            rug.firstMaterial?.diffuse.contents = colors[[3,0,2][i]]
            let node = SCNNode(geometry:rug)
            node.position.y = Float(i-2)*0.009
            body.addChildNode(node)
        }
        draw(.stand,.stand,0)
    }
    private func shape(_ a: V3,_ b: V3,_ radius:Float,_ depth:Float,_ color:Int,_ rounding:Float = 0.045) {
        if slot == parts.count {
            let ball = SCNSphere(radius:1)
            ball.segmentCount = 28
            ball.firstMaterial?.diffuse.contents = colors[color]
            ball.firstMaterial?.lightingModel = .blinn
            let node = SCNNode(geometry:ball)
            body.addChildNode(node); parts.append(node)
        }
        let node = parts[slot]; slot += 1
        let d = b-a
        node.simdPosition = (a+b)/2
        node.simdScale = V3(radius, simd_length(d)/2+rounding,depth)
        node.simdOrientation = simd_length(d) > 0.001 ? simd_quatf(from:V3(0,1,0),to:simd_normalize(d)) : simd_quatf(angle:0,axis:V3(0,1,0))
    }
    private func draw(_ a:Pose,_ b:Pose,_ t:Float) {
        slot = 0
        func mix(_ s:V3,_ r:V3,_ j:V3,_ d:V3) -> V3 {
            func point(_ pose:Pose)->V3 {
                switch pose { case .stand:return s; case .bow:return r; case .sit:return j; case .down:return d }
            }
            return point(a)*(1-t)+point(b)*t
        }
        let hip = mix(V3(-0.15,0.92,0),V3(-0.27,0.91,0),V3(-0.31,0.27,0),V3(-0.22,0.55,0))
        let tilt = mix(.zero,V3(1.52,0,0),.zero,V3(2.109,0,0)).x
        let up = V3(sin(tilt),cos(tilt),0)
        let shoulder = hip + 0.55*up
        let head = shoulder + 0.245*up
        shape(hip-0.09*up,shoulder,0.176,0.235,1,0.085)
        shape(shoulder,head,0.074,0.078,0)
        shape(head-0.04*up,head+0.04*up,0.118,0.112,0,0.11)
        shape(head+0.085*up,head+0.117*up,0.116,0.109,1,0.046)
        for z:Float in [-1,1] {
            let leg = V3(0,0,0.105*z)
            let ankle = mix(V3(-0.15,0.095,0),V3(-0.15,0.095,0),V3(-0.34,0.09,0),V3(-0.52,0.10,0))+leg
            let v = hip+leg-ankle
            let length = simd_length(v)
            let forward = simd_normalize(V3(v.y,-v.x,0))
            let reach = sqrt(max(Float(0),Float(0.416*0.416)-length*length/4))
            let knee = ankle + v*0.5 + forward*reach
            let toe = mix(V3(0.025,0.05,0),V3(0.025,0.05,0),V3(-0.50,0.05,0),V3(-0.48,0.045,0))+leg
            shape(ankle,knee,0.089,0.086,2,0.081)
            shape(hip+leg,knee,0.123,0.111,2,0.09)
            shape(ankle,toe,0.06,0.066,0,0.046)
            let upper = shoulder+V3(0,0,0.196*z)
            let wrist = mix(V3(0.037,1.19+z*0.035,0.018*z),V3(0.01,0.525,0.105*z),V3(0.037,0.239,0.105*z),V3(0.44,0.055,0.215*z))
            let elbow = mix(V3(-0.08,1.15,0.25*z),V3(0.17,0.68,0.225*z),V3(-0.24,0.48,0.228*z),V3(0.11,0.22,0.30*z))
            shape(upper,elbow,0.082,0.082,1,0.067)
            shape(elbow,wrist,0.068,0.068,1,0.054)
            shape(wrist,wrist+mix(V3(0.008,0,-0.099*z),V3(-0.043,-0.08,0),V3(0.085,-0.035,0),V3(0.12,0,0)),0.042,0.043,0,0.025)
        }
    }
    func update(_ next:Pose, reduced:Bool) {
        if reduced {
            stop(); current = next; target = next; draw(next,next,0); return
        }
        guard next != target else { return }
        target = next
        // Never swing directly from standing to prostration.
        path = (current == .stand && next == .down) || (current == .down && next == .stand) ? [.sit,next] : [next]
        if clock == nil {
            start = CACurrentMediaTime()
            let link = CADisplayLink(target:self,selector:#selector(tick))
            link.add(to:.main,forMode:.common); clock = link
        }
    }
    @objc private func tick() {
        guard let next = path.first else { stop(); return }
        let t = Float(min(1,(CACurrentMediaTime()-start)/0.82))
        draw(current,next,t*t*(3-2*t))
        if t >= 1 { current = next; path.removeFirst(); start = CACurrentMediaTime(); if path.isEmpty { stop() } }
    }
    func stop() { clock?.invalidate(); clock = nil; path.removeAll() }
}
struct PrayerModel: UIViewRepresentable {
    let pose: Pose
    let yaw: Double
    @Environment(\.accessibilityReduceMotion) var reduced
    func makeCoordinator() -> PrayerRig { PrayerRig() }
    func makeUIView(context:Context) -> SCNView {
        let v = SCNView(frame:.zero)
        v.scene = context.coordinator.scene
        v.pointOfView = context.coordinator.camera
        v.backgroundColor = .clear
        v.antialiasingMode = .multisampling4X
        context.coordinator.update(pose,reduced:true)
        return v
    }
    func updateUIView(_ view:SCNView,context:Context) {
        context.coordinator.body.eulerAngles.y = Float(yaw * .pi / 180)
        context.coordinator.update(pose,reduced:reduced)
    }
    static func dismantleUIView(_ uiView:SCNView,coordinator:PrayerRig) { coordinator.stop() }
}
