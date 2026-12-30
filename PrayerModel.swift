import SwiftUI
import SceneKit
import simd

private typealias V3 = SIMD3<Float>
struct PrayerFigure:Decodable {
    struct Mesh:Decodable {
        let v:[Float],n:[Float],t:[Int32]
        func vectors(_ data:[Float])->[SCNVector3] {
            stride(from:0,to:data.count,by:3).map{SCNVector3(data[$0],data[$0+1],data[$0+2])}
        }
        func geometry()->SCNGeometry {
            let positions=SCNGeometrySource(vertices:vectors(v))
            let normals=SCNGeometrySource(normals:vectors(n))
            let faces=SCNGeometryElement(indices:t,primitiveType:.triangles)
            return SCNGeometry(sources:[positions,normals],elements:[faces])
        }
    }
    struct Part:Decodable {let key:String,color:Int}
    let colors:[String],parts:[Part],poses:[String:[[Float]]],meshes:[String:Mesh]
    static func read(from bundle:Bundle,profile:PrayerProfile = .male)->PrayerFigure? {
        guard let url=bundle.url(forResource:profile.figureName,withExtension:"json"),
              let data=try? Data(contentsOf:url),
              let model=try? JSONDecoder().decode(Self.self,from:data),
              model.parts.allSatisfy({model.meshes[$0.key] != nil && model.colors.indices.contains($0.color)}),
              model.poses.values.allSatisfy({$0.count==model.parts.count && $0.allSatisfy{$0.count==10}})
        else {return nil}
        return model
    }
}
@MainActor final class PrayerRig:NSObject {
    let scene=SCNScene(),camera=SCNNode(),body=SCNNode()
    private static let male=PrayerFigure.read(from:Bundle.main,profile:.male)
    private static let female=PrayerFigure.read(from:Bundle.main,profile:.female)
    private let figure:PrayerFigure?
    private var parts=[SCNNode]()
    private var current="stand", destination="stand"
    private var path=[String]()
    private var clock:CADisplayLink?
    private var start:CFTimeInterval=0
    private var scale:Double=2.19
    var aspect:Double=1.1 { didSet {zoom()} }
    var available:Bool {figure != nil}
    private func zoom(){camera.camera?.orthographicScale=max(scale,1.56/max(0.5,aspect))}
    init(profile:PrayerProfile) {
        figure = profile == .female ? Self.female:Self.male
        super.init()
        let root=scene.rootNode
        root.addChildNode(body)
        let lens=SCNCamera()
        lens.usesOrthographicProjection=true
        lens.zNear=0.1; lens.zFar=30
        camera.camera=lens
        root.addChildNode(camera)
        for (i,p) in [V3(3.2,5.4,4.1),V3(-3,4,-3),V3(0,4,0)].enumerated(){
            let node=SCNNode(), light=SCNLight()
            light.type=i==2 ? .ambient:.directional
            light.intensity=[810,470,410][i]
            if i==0 {
                light.castsShadow=true;light.shadowRadius=5;light.shadowSampleCount=8
                light.shadowColor=UIColor.black.withAlphaComponent(0.34)
                light.orthographicScale=2.8
            }
            node.light=light; node.simdPosition=p;node.look(at:SCNVector3Zero)
            root.addChildNode(node)
        }
        guard let model=figure else{return}
        let materials=model.colors.map {hex -> SCNMaterial in
            let n=Int(hex,radix:16) ?? 0
            let material=SCNMaterial()
            material.diffuse.contents=UIColor(red:CGFloat((n>>16)&255)/255,green:CGFloat((n>>8)&255)/255,blue:CGFloat(n&255)/255,alpha:1)
            material.lightingModel = .blinn
            material.specular.contents=UIColor(white:0.11,alpha:1)
            material.isDoubleSided=true
            return material
        }
        var cache=[String:SCNGeometry]()
        for part in model.parts {
            let id=part.key+String(part.color)
            guard let mesh=model.meshes[part.key] else {continue}
            let geom=cache[id] ?? mesh.geometry()
            geom.materials=[materials[part.color]];cache[id]=geom
            let node=SCNNode(geometry:geom)
            body.addChildNode(node);parts.append(node)
        }
        for (i,color) in [5,2,3,2,8].enumerated() {
            let inset:[CGFloat]=[0,0.038,0.053,0.118,0.126]
            let rug=SCNBox(width:1.98-inset[i],height:0.006,length:1.02-inset[i],chamferRadius:0.003)
            rug.materials=[materials[color]]
            let node=SCNNode(geometry:rug)
            node.position.y=Float(i-4)*0.004-0.003
            node.castsShadow=false;body.addChildNode(node)
        }
        draw("stand","stand",0)
    }
    private func draw(_ from:String,_ to:String,_ t:Float) {
        guard let model=figure,let a=model.poses[from],let b=model.poses[to] else{return}
        SCNTransaction.begin();SCNTransaction.disableActions=true
        for (i,node) in parts.enumerated(){
            let p=a[i],q=b[i]
            func at(_ k:Int)->Float {p[k]+(q[k]-p[k])*t}
            node.simdPosition=V3(at(0),at(1),at(2))
            let qa=simd_quatf(ix:p[3],iy:p[4],iz:p[5],r:p[6])
            let qb=simd_quatf(ix:q[3],iy:q[4],iz:q[5],r:q[6])
            node.simdOrientation=simd_slerp(qa,qb,t)
            node.simdScale=V3(at(7),at(8),at(9))
        }
        func height(_ key:String)->Float {
            switch key {
            case "down":return 0.41
            case "low","bow":return 0.52
            case "reach","sit":return 0.59
            case "kneel":return 0.68
            case "halfBow","squat":return 0.78
            default:return 0.88
            }
        }
        let h=height(from)*(1-t)+height(to)*t
        scale=Double(1.47+0.84*h);zoom()
        camera.simdPosition=V3(2,h+1.41,5.49)
        camera.look(at:SCNVector3(0,h,0))
        SCNTransaction.commit()
    }
    static func steps(from:String,to:String)->[String] {
        let graph=["lift":["stand"],"stand":["lift","halfBow","straight"],"halfBow":["stand","bow","straight"],"bow":["halfBow"],"straight":["halfBow","stand","squat"],"squat":["straight","kneel"],"kneel":["squat","sit","reach"],"reach":["sit","kneel","low"],"sit":["reach","kneel"],"low":["down","reach"],"down":["low"]]
        var queue=[[from]],seen:Set<String>=[from]
        while !queue.isEmpty {
            let route=queue.removeFirst()
            guard let p=route.last else{break}
            if p==to {return Array(route.dropFirst())}
            for n in graph[p] ?? [] where seen.insert(n).inserted {queue.append(route+[n])}
        }
        return [to]
    }
    func update(_ next:Pose,reduced:Bool){
        let key=next.rawValue
        if reduced {stop();current=key;destination=key;draw(key,key,0);return}
        guard destination != key else{return}
        destination=key
        if let underway=path.first {path=[underway]+Self.steps(from:underway,to:key)}
        else {path=Self.steps(from:current,to:key)}
        if clock==nil && !path.isEmpty {
            start=CACurrentMediaTime()
            let link=CADisplayLink(target:self,selector:#selector(tick))
            link.preferredFramesPerSecond=60
            link.add(to:.main,forMode:.common);clock=link
        }
    }
    @objc private func tick(){
        guard let next=path.first else{stop();return}
        let t=Float(min(1,(CACurrentMediaTime()-start)/0.38))
        draw(current,next,t*t*(3-2*t))
        if t>=1 {current=next;path.removeFirst();start=CACurrentMediaTime();if path.isEmpty {stop()}}
    }
    func stop(){clock?.invalidate();clock=nil;path.removeAll()}
}
struct PrayerModel:UIViewRepresentable {
    let pose:Pose
    let yaw:Double
    let profile:PrayerProfile
    @Environment(\.accessibilityReduceMotion) var reduced
    func makeCoordinator()->PrayerRig {PrayerRig(profile:profile)}
    func makeUIView(context:Context)->SCNView {
        let v=SCNView(frame:.zero)
        v.scene=context.coordinator.scene
        v.pointOfView=context.coordinator.camera
        v.backgroundColor = .clear
        v.antialiasingMode = .multisampling4X
        if !context.coordinator.available {
            let message=UILabel(frame:v.bounds)
            message.autoresizingMask=[.flexibleWidth,.flexibleHeight]
            message.text="3D-Modell fehlt. Bitte App-Paket prüfen."
            message.numberOfLines=0;message.textAlignment = .center
            v.addSubview(message)
        }
        context.coordinator.update(pose,reduced:true)
        return v
    }
    func updateUIView(_ view:SCNView,context:Context){
        if view.bounds.height>0 {context.coordinator.aspect=Double(view.bounds.width/view.bounds.height)}
        context.coordinator.body.eulerAngles.y=Float(yaw * .pi / 180)
        context.coordinator.update(pose,reduced:reduced)
    }
    static func dismantleUIView(_ uiView:SCNView,coordinator:PrayerRig){coordinator.stop()}
}
