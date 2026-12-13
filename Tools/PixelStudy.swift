import Foundation
import CoreGraphics
import UniformTypeIdentifiers
import ImageIO
#if INK
func drawPixelCloud(_ g:PixelGrid,_ id:Friend,_ p:Pose,yaw:Float,elevation:Float) {fatalError()}
#else
func drawPixelInk(_ g:PixelGrid,_ p:Pose,yaw:Float,elevation:Float) {fatalError()}
#endif
@main struct PixelStudy {
    static func main() throws {
        let args=CommandLine.arguments
        guard args.count>=4 else {
            print("pixels ink|peach|blue output.png front|turn|look|motion|atlas|gait|all [magnification] [yaw degrees]")
            return
        }
        let id:Friend=args[1]=="peach" ? .peach : args[1]=="blue" ? .blue : .ink
        var poses=[(Pose,Float)]()
        var cols=1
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
        case "motion":
            cols=4
            poses=[Pose(),Pose(blink:1,smile:1,blush:1),Pose(tilt:0.18,right:1,wave:1),Pose(lookY:0.8,left:1,right:1,open:1),
                   Pose(lookY:-0.8,blink:0.3,nod:0.1,smile:-1,crouch:0.75),Pose(blink:1,sit:1,sleep:1),
                   Pose(tilt:-0.26,smile:1,blush:1,hug:1),Pose(mouth:1,stretch:0.3,jump:18,airborne:1,open:0.9)].map{($0,0)}
        case "gait":
            cols=4
            for i in 0..<8 {poses.append((Pose(run:i<4 ? 1 : -1,stride:Float(i) * .pi/2),0))}
        case "atlas":
            cols=8
            for row in 0..<11 {
                for col in 0..<8 { poses.append((col<AtlasMotion.counts[row] ? AtlasMotion.sample(id,row:row,col:col) : Pose(time:-1000),0)) }
            }
        case "all":
            cols=8
            for m in Move.allCases {poses.append((Motion.sample(id,m,m.duration*0.48,clock:1.33),0))}
        default: poses=[(Pose(),0)]
        }
        let ratio=args.count>4 ? Int(args[4])! : 6
        let yaw=(args.count>5 ? Float(args[5])! : 0) * .pi/180
        let xsize=96*cols*ratio,ysize=104*((poses.count+cols-1)/cols)*ratio
        var words=[UInt32](repeating:0xffd4dcea,count:xsize*ysize)
        let grid=PixelGrid()
        var elapsed:Double=0, count=0
        for (i,(p,angle)) in poses.enumerated() where p.time > -999 {
            let start=CFAbsoluteTimeGetCurrent()
            grid.clear()
            if id == .ink {drawPixelInk(grid,p,yaw:yaw+angle+p.spin,elevation:0)}
            else {drawPixelCloud(grid,id,p,yaw:yaw+angle+p.spin,elevation:0)}
            elapsed+=CFAbsoluteTimeGetCurrent()-start;count+=1
            for y in 0..<104 {for x in 0..<96 {
                let c=grid.get(x-48-Int((p.sway/2).rounded()),97-y-Int((p.jump/2).rounded()))
                if c<0 {continue}
                let base=(i/cols*104+y)*ratio*xsize+(i%cols*96+x)*ratio
                for v in 0..<ratio {for u in 0..<ratio {words[base+v*xsize+u]=0xff000000|UInt32(c)}}
            }}
        }
        print(String(format:"%d poses, %.3f ms average",count,elapsed*1000/Double(count)))
        let data=words.withUnsafeBytes{ Data($0) }
        let image=CGImage(width:xsize,height:ysize,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:xsize*4,
             space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedFirst.rawValue).union(.byteOrder32Little),
             provider:CGDataProvider(data:data as CFData)!,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
        let sink=CGImageDestinationCreateWithURL(URL(fileURLWithPath:args[2]) as CFURL,UTType.png.identifier as CFString,1,nil)!
        CGImageDestinationAddImage(sink,image,nil)
        if !CGImageDestinationFinalize(sink) {exit(1)}
    }
}
