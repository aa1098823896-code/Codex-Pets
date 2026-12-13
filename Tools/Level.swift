import Foundation
import Metal
@main struct Level {
 static func main() throws {
    let engine = try Engine(shader:URL(fileURLWithPath:"Sources/Render.metal"))
    let target = Target()
    let tex = engine.texture(1160,604)
    let grid=PixelGrid()
    for actor:Friend in [.peach,.blue] {
        engine.load(actor)
        let frame=engine.render(target:target,to:tex,clear:MTLClearColorMake(0.816,0.863,0.92,1),actors:[(actor,Pose(),Stage(x:861,y:543,scale:3,shadow:false))])
        frame.commit(); frame.waitUntilCompleted()
        drawPixelCloud(grid,actor,Pose(),yaw:0,elevation:0)
        var words=[UInt32](repeating:0xffd0dceb,count:580*604)
        for y in 0..<604 { for x in 0..<580 {
            let c=grid.get(x/6-48,90-y/6)
            if c>=0 {words[y*580+x]=0xff000000|UInt32(c)}
        }}
        words.withUnsafeBytes {tex.replace(region:MTLRegionMake2D(0,0,580,604),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:580*4)}
        try writePNG(imageFromTexture(tex),"QA/\(actor.name)正面.png");grid.clear()
    }
 }
}
