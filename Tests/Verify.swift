import Foundation
import Metal
import QuartzCore
import simd
import ImageIO
import CoreGraphics

private func assertOK(_ ok:Bool,_ what:@autoclosure ()->String) {
    if !ok {fatalError(what())}
}
private func save(_ object:Any,_ path:String) throws {
    let data=try JSONSerialization.data(withJSONObject:object,options:[.prettyPrinted,.sortedKeys])
    try data.write(to:URL(fileURLWithPath:path),options:.atomic)
}
private func times(_ a:[Double])->[String:Double] {
    let b=a.sorted()
    func q(_ f:Double)->Double {b[Int(Double(b.count-1)*f)]}
    return ["p50":q(0.5),"p95":q(0.95),"p99":q(0.99),"max":b.last!,
            "mean":a.reduce(0,+)/Double(a.count)]
}
struct Extent {
    var low=Point(repeating:.infinity)
    var high=Point(repeating:-.infinity)
    mutating func add(_ q:Point) {
        low=simd_min(low,q);high=simd_max(high,q)
    }
    var array:[Float] {[low.x,low.y,high.x,high.y]}
}
@main struct Verify {
    static func main() throws {
        let dir=CommandLine.arguments.dropFirst().first ?? "QA"
        try FileManager.default.createDirectory(atPath:dir,withIntermediateDirectories:true)
        let engine=try Engine(shader:URL(fileURLWithPath:"Sources/Render.metal"))
        for id in Friend.allCases {engine.load(id)}
        try verify(dir)
        try matchArt(dir)
        try benchmark(engine,dir)
    }
    static func verify(_ dir:String) throws {
        let grid=PixelGrid()
        var scanned=0,flat=0,normalFrames=0,particleCount=0
        var worst:Float=0
        var extents=[String:Any]()
        var pixelBounds=Extent(),effects=Extent()
        var flightTime=[Double](),flightEnd=[Float]()
        var sampleWarnings=[String]()
        var totalDetached=0
        let choices=Move.categories.flatMap{$0.1}
        assertOK(choices.count==Set(choices).count,"duplicate control")
        for id in Friend.allCases {
            var entry=[String:[Float]]()
            func level(_ pose:Pose) {
                let mat=(id == .ink ? poseMoheng(pose):posePlush(pose,id))[1]
                let s=abs(atan2(mat.columns.0.y,mat.columns.0.x))*180/Float.pi
                worst=max(worst,s)
                assertOK(pose.roll==0 && pose.tilt==0 && s<0.0001,"\(id) unexpectedly tilted \(s)")
                flat+=1
            }
            level(Pose())
            for r in [0,9,10] {for c in 0..<(r==0 ? 7:8) {level(AtlasMotion.sample(id,row:r,col:c))}}
            let animator=Animator(id)
            animator.trigger(.idle,now:901,instant:true)
            for i in 0..<2400 {
                let a=Float(i)*turn/377
                let p=animator.update(901+Double(i)/120,target:i<1160 ? .zero:Point(sin(a),cos(a))).pose
                level(p)
            }
            for move in Move.allCases {
                var bounds=Extent()
                let count=Int((move.duration*120).rounded(.up))
                for k in 0...count {
                    let t=Float(k)/Float(count)*move.duration
                    let p=Motion.sample(id,move,t,clock:t)
                    if move == .idle || move == .round {level(p)}
                    let bones=id == .ink ? poseMoheng(p):posePlush(p,id)
                    for b in bones {
                        let d=b.determinant
                        assertOK(d.isFinite && abs(d)>0.00000001,"bad bone \(move) \(t)")
                    }
                    for m in Effects.sample(id,move,t,p) {
                        let xy=Point(m.xywh.x,m.xywh.y)
                        let ex=Point(m.xywh.z,m.xywh.w)
                        let f=abs(sin(m.aux.y)),g=abs(cos(m.aux.y))
                        let offset=Point(ex.x*g+ex.y*f,ex.x*f+ex.y*g)
                        effects.add(xy+offset);effects.add(xy-offset);particleCount+=1
                    }
                    normalFrames+=1
                    if k%4 != 0 && k != count {continue}
                    renderSprite(grid,id:id,pose:p)
                    let cs=cos(p.roll),sn=sin(p.roll)
                    var occupied=0,seed=0
                    for j in grid.words.indices where grid.words[j] != 0 {
                        let x=(j&127)-64,y=111-j/128
                        assertOK(x>(-64) && x<63 && y>(-16) && y<111,"pixel cropped \(id) \(move) \(t) \(x) \(y)")
                        assertOK(grid.words[j]>>24 == 255,"soft pixel")
                        let u=Float(x*2),v=Float(y*2-77)
                        let q=Point(cs*u-sn*v+p.sway,sn*u+cs*v+78+p.jump)
                        bounds.add(q);pixelBounds.add(q)
                        occupied+=1;seed=j
                    }
                    assertOK(occupied>650,"missing sprite \(id) \(move)")
                    if k%12==0 {
                        var queue=[seed]
                        var visited=grid.words
                        visited[seed]=0
                        var read=0
                        while read<queue.count {
                            let next=queue[read]
                            for delta in [-129,-128,-127,-1,1,127,128,129] where visited[next+delta] != 0 {
                                queue.append(next+delta);visited[next+delta]=0
                            }
                            read+=1
                        }
                        if queue.count<occupied {
                            totalDetached+=1
                            if sampleWarnings.count<16 {sampleWarnings.append("\(id) \(move) \(t) \(occupied-queue.count)")}
                        }
                    }
                    scanned+=1
                }
                entry[move.rawValue]=bounds.array
            }
            extents[id.slug]=entry
        }
        for rate in [60,90,120,144,165,240] {
            var f=Flight(center:Point(546,135),velocity:Point(1200,1390))
            for _ in 0..<(rate*5) {
                f.advance(1/Float(rate),lower:Point(60,40),upper:Point(1600,860))
                assertOK(f.center.x>=60 && f.center.x<=1600 && f.center.y>=40 && f.center.y<=860,"flight escaped")
                if f.done {break}
            }
            assertOK(f.done && f.center.y==40,"flight not grounded")
            flightTime.append(Double(f.age));flightEnd.append(f.center.x)
        }
        print("Level",flat,worst,"checked",normalFrames,"rasterized",scanned,"pixel",pixelBounds.array,"marks",effects.array,"components",totalDetached,sampleWarnings)
        try save(["moves":Move.allCases.count,"selectable":choices.count,"level_checks":flat,"max_abs_neutral_head_roll_deg":worst,
            "poses_120hz":normalFrames,"pixel_samples":scanned,"pixel_bounds":pixelBounds.array,"effect_boxes":effects.array,
            "marks":particleCount,"pixel_extent_by_move":extents,"samples_with_multiple_components":totalDetached,
            "examples":sampleWarnings,"flight_hz":[60,90,120,144,165,240],"flight_s":flightTime,"landing_x":flightEnd] as [String:Any],dir+"/poses.json")
    }
    static func matchArt(_ dir:String) throws {
        let grid=PixelGrid()
        var counted=0
        for id in Friend.allCases {
            let source=URL(fileURLWithPath:"宠物包/经典版/\(id.slug)-pixel/spritesheet.webp")
            guard let file=CGImageSourceCreateWithURL(source as CFURL,nil),
                  let image=CGImageSourceCreateImageAtIndex(file,0,nil) else {throw ArtError.unavailable("不能读取图集 \(source)")}
            let w=image.width,h=image.height
            let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
                              space:CGColorSpace(name:CGColorSpace.sRGB)!,
                              bitmapInfo:CGImageAlphaInfo.premultipliedFirst.rawValue|CGBitmapInfo.byteOrder32Little.rawValue)!
            ctx.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
            let words=ctx.data!.assumingMemoryBound(to:UInt32.self)
            for r in 0..<11 {
                for c in 0..<(AtlasMotion.counts[r]+(r==0 ? 1:0)) {
                    let pose=AtlasMotion.sample(id,row:r,col:c)
                    renderSprite(grid,id:id,pose:pose)
                    let dx=Int((pose.sway*0.5).rounded()),dy=Int((pose.jump*0.5).rounded())
                    var mismatch=0
                    for y in 0..<208 {for x in 0..<192 {
                        let u=x/2-48-dx,v=97-y/2-dy
                        let value=grid.get(u,v)
                        let pixel=value<0 ? 0:0xff000000 | UInt32(value)
                        let packaged=words[(r*208+y)*w+c*192+x]
                        if pixel != packaged {mismatch+=1}
                    }}
                    if mismatch>0 {throw ArtError.unavailable("\(id) row \(r) col \(c) mismatch \(mismatch)")}
                    counted+=1
                }
            }
        }
        try save(["images":counted,"rgba_pixels":counted*192*208,"differences":0],dir+"/pixel-match.json")
        print("Pixel-for-pixel match",counted)
    }
    static func benchmark(_ engine:Engine,_ dir:String) throws {
        let target=Target()
        let factor:Float=1.64
        let tex=engine.texture(3*414,432)
        let runs=Move.allCases.count*24
        var summary=[String:Any]()
        for edition in Edition.allCases {
            var cpu=[Double](),gpu=[Double](),wall=[Double]()
            var under=0
            for i in -60..<runs {
                try autoreleasepool {
                    let start=CACurrentMediaTime()
                    var actors=[(Friend,Pose,Stage)]()
                    let m=Move.allCases[(max(i,0)/24)%Move.allCases.count]
                    let t=Float(max(i,0)%24)/24*m.duration
                    for id in Friend.allCases {
                        let clock=Float(i)/120
                        let p=Motion.sample(id,m,t,clock:clock,gaze:m == .idle ? Point(sin(clock),cos(clock)):.zero)
                        let x=Float(id.rawValue)*414+207
                        let stage=Stage(x:x,y:391,scale:factor,shadow:true,strandRatio:factor*0.43,marks:Effects.sample(id,m,t,p),edition:edition)
                        actors.append((id,p,stage))
                    }
                    let b=engine.render(target:target,to:tex,actors:actors)
                    b.commit()
                    let submitted=CACurrentMediaTime()
                    b.waitUntilCompleted()
                    let end=CACurrentMediaTime()
                    if let e=b.error {throw e}
                    if i>=0 {
                        cpu.append((submitted-start)*1000);gpu.append((b.gpuEndTime-b.gpuStartTime)*1000)
                        wall.append((end-start)*1000)
                        if end-start<1/120.0 {under+=1}
                    }
                }
            }
            summary[edition.rawValue]=["cpu_submit_ms":times(cpu),"gpu_ms":times(gpu),"wall_ms":times(wall),
               "within_120hz_budget":under,"total_samples":wall.count] as [String:Any]
            print(edition,"CPU",times(cpu)["p95"]!,"GPU",times(gpu)["p95"]!,"wall",times(wall)["p95"]!,under,runs)
        }
        summary["units"]="ms, synchronous offscreen batch of three actors; 24 phases per action, 60 warmups; excludes window server"
        summary["device"]=engine.device.name
        summary["width"]=tex.width;summary["height"]=tex.height
        summary["models"]=Dictionary(uniqueKeysWithValues:engine.models.map{($0.key.slug,["bytes":$0.value.bytes,"triangles":$0.value.indexCount/3,"strands":$0.value.strandCount])})
        try save(summary,dir+"/offscreen.json")
    }
}
