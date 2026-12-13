import Foundation
import Metal
import CoreGraphics

@main struct Export {
    static func main() throws {
        let path=CommandLine.arguments.count>1 ? CommandLine.arguments[1] : "Build/atlas"
        try FileManager.default.createDirectory(atPath:path,withIntermediateDirectories:true)
        let engine=try Engine(shader:URL(fileURLWithPath:"Sources/Render.metal"))
        let factor=3
        let w=192*factor,h=208*factor
        let tex=engine.texture(w*8,h)
        let canvas=Target()
        for id in Friend.allCases {
            engine.load(id)
            let size:Float=id == .ink ? 0.955 : 0.988
            let dir=path+"/toy/"+id.slug
            try FileManager.default.createDirectory(atPath:dir,withIntermediateDirectories:true)
            for row in 0..<11 {
                try autoreleasepool {
                    var actors=[(Friend,Pose,Stage)]()
                    let n=AtlasMotion.counts[row]+(row==0 ? 1:0)
                    for col in 0..<n {
                        let p=AtlasMotion.sample(id,row:row,col:col)
                        let s=Stage(x:Float(col*w+w/2),y:Float(factor*195),scale:Float(factor)*size,shadow:false)
                        actors.append((id,p,s))
                    }
                    let b=engine.render(target:canvas,to:tex,actors:actors)
                    b.commit();b.waitUntilCompleted()
                    if let e=b.error {throw e}
                    let src=imageFromTexture(tex)
                    let stride=192*8*4
                    let c=CGContext(data:nil,width:192*8,height:208,bitsPerComponent:8,bytesPerRow:stride,
                                    space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
                    c.interpolationQuality = .high
                    c.draw(src,in:CGRect(x:0,y:0,width:192*8,height:208))
                    try writePNG(c.makeImage()!,dir+"/row-\(row).png")
                }
            }
            let pixelDir=path+"/pixel/"+id.slug
            try FileManager.default.createDirectory(atPath:pixelDir,withIntermediateDirectories:true)
            let grid=PixelGrid()
            for row in 0..<11 {
                var words=[UInt32](repeating:0,count:1536*208)
                for col in 0..<(AtlasMotion.counts[row]+(row==0 ? 1:0)) {
                    let pose=AtlasMotion.sample(id,row:row,col:col)
                    renderSprite(grid,id:id,pose:pose)
                    let dx=Int((pose.sway*0.5).rounded())
                    let dy=Int((pose.jump*0.5).rounded())
                    for v in 0..<128 {
                        for u in 0..<128 {
                            let c=grid.words[v*128+u]
                            if c==0 {continue}
                            let x=u-64+48+dx
                            let y=v-111+97-dy
                            precondition(x>=1 && x<95 && y>=1 && y<103,"像素越界 \(id) \(row)/\(col) (\(x),\(y))")
                            let index=y*2*1536+col*192+x*2
                            words[index]=c;words[index+1]=c;words[index+1536]=c;words[index+1537]=c
                        }
                    }
                }
                let data=words.withUnsafeBytes{Data($0)}
                let image=CGImage(width:1536,height:208,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:1536*4,
                    space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedFirst.rawValue).union(.byteOrder32Little),
                    provider:CGDataProvider(data:data as CFData)!,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
                try writePNG(image,pixelDir+"/row-\(row).png")
            }
            print("已渲染 "+id.name)
        }
    }
}
