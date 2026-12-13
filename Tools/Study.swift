import Foundation
import Metal
import QuartzCore
#if INK
func makePlush(_ id:Friend)->Artwork { fatalError() }
func posePlush(_ p:Pose,_ id:Friend)->[Mat] { fatalError() }
#elseif PLUSH
func makeMoheng()->Mesh { fatalError() }
func poseMoheng(_ p:Pose)->[Mat] {fatalError()}
#endif
@main struct Study {
    static func main() throws {
        let args=CommandLine.arguments
        guard args.count>=4 else {
            print("study peach|blue|ink output.png front|turn|look|motion|profile|gait [pixels-per-unit] [yaw degrees] [elevation degrees]")
            return
        }
        let which:Friend = args[1]=="peach" ? .peach : args[1]=="blue" ? .blue : .ink
        let t = CACurrentMediaTime()
        let engine = try Engine(shader:URL(fileURLWithPath:"Sources/Render.metal"))
        let t1 = CACurrentMediaTime()
        engine.load(which)
        let m = engine.models[which]!
        print("Metal setup \(Int((t1-t)*1000))ms | build \(Int((CACurrentMediaTime()-t1)*1000))ms | vertices \(m.skin.length/48), tris \(m.indexCount/3), hairs \(m.strandCount), \(m.bytes) B")
        var poses = [(Pose,Float)]()
        var cols = 1
        switch args[3] {
        case "turn":
            cols=4
            for i in 0..<8 {poses.append((Pose(),Float(i) * .pi/4))}
        case "look":
            cols=4
            for i in 0..<16 {
                let a=Float(i) * .pi/8
                poses.append((Pose(lookX:sin(a),lookY:cos(a)),0))
            }
        case "profile":
            cols=3; poses=[(Pose(),-.pi/5),(Pose(),0),(Pose(),.pi/5)]
        case "motion":
            cols=4
            poses=[Pose(),Pose(blink:1,smile:1,blush:1),Pose(tilt:0.18,right:1,wave:1),Pose(lookY:0.8,left:1,right:1,open:1),
                   Pose(lookY:-0.8,blink:0.3,nod:0.1,smile:-1,crouch:0.75),Pose(blink:1,sit:1,sleep:1),
                   Pose(tilt:-0.26,smile:1,blush:1,hug:1),Pose(mouth:1,stretch:0.3,jump:18,airborne:1,open:0.9)].map{($0,0)}
        case "gait":
            cols=4
            for i in 0..<8 {poses.append((Pose(run:i<4 ? 1 : -1,stride:Float(i) * .pi/2),0))}
        default: poses=[(Pose(),0)]
        }
        let ratio = args.count>4 ? Int(args[4])! : 3
        let yaw = (args.count>5 ? Float(args[5])! : 0) * .pi/180
        let elev = (args.count>6 ? Float(args[6])! : 0) * .pi/180
        let w=192*ratio,h=208*ratio
        let tex=engine.texture(w*cols,h*(poses.count/cols))
        let target=Target()
        var actors=[(Friend,Pose,Stage)]()
        for (i,entry) in poses.enumerated() {
            let stage=Stage(x:Float(w*(i%cols)+w/2),y:Float(h*(i/cols)+ratio*195),scale:Float(ratio),yaw:yaw+entry.1,elevation:elev)
            actors.append((which,entry.0,stage))
        }
        let clear = args.count>7 ? transparent : MTLClearColorMake(0.785,0.819,0.86,1)
        let cb = engine.render(target:target,to:tex,clear:clear,actors:actors)
        cb.commit(); cb.waitUntilCompleted()
        if let e=cb.error {throw e}
        print("GPU \((cb.gpuEndTime-cb.gpuStartTime)*1000)ms for \(actors.count) actor(s)")
        try writePNG(imageFromTexture(tex),args[2])
    }
}
