import Foundation
import CoreGraphics

// Native sRGB, discrete bands, integer cells. The16px and 32px variants use
// a single silhouette so the launcher remains legible at its smallest size.
@main enum Icon {
    static func main() throws {
        let out="Build/Friends.iconset"
        try FileManager.default.createDirectory(atPath:out,withIntermediateDirectories:true)
        for n in [16,32,128,256,512] {for dpi in 1...2 {
            let w=n*dpi
            let cs=CGColorSpace(name:CGColorSpace.sRGB)!
            let ctx=CGContext(data:nil,width:w,height:w,bitsPerComponent:8,bytesPerRow:4*w,space:cs,
                              bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.scaleBy(x:CGFloat(w)/1024,y:-CGFloat(w)/1024);ctx.translateBy(x:0,y:-1024)
            func color(_ c:Int,_ alpha:CGFloat=1)->CGColor {
                CGColor(srgbRed:CGFloat((c>>16)&255)/255,green:CGFloat((c>>8)&255)/255,blue:CGFloat(c&255)/255,alpha:alpha)
            }
            let path=CGPath(roundedRect:CGRect(x:94,y:94,width:836,height:836),cornerWidth:187,cornerHeight:187,transform:nil)
            ctx.saveGState()
            ctx.setShadow(offset:CGSize(width:0,height:-9),blur:15,color:color(0x2f1b59,0.28))
            ctx.addPath(path);ctx.setFillColor(color(0x7b6fc7));ctx.fillPath()
            ctx.restoreGState()
            ctx.addPath(path);ctx.clip()
            let colors=[color(0x373c84),color(0x6655c1),color(0xa478d7),color(0xffbaac)]
            let stops:[CGFloat]=[0,0.4,0.75,1]
            let grad=CGGradient(colorsSpace:cs,colors:colors as CFArray,locations:stops)!
            ctx.drawLinearGradient(grad,start:CGPoint(x:508,y:94),end:CGPoint(x:508,y:930),options:[])
            ctx.setLineWidth(13);ctx.addPath(path);ctx.setStrokeColor(color(0xfaf9ff,0.30));ctx.strokePath()
            func rect(_ x:Int,_ y:Int,_ a:Int,_ b:Int,_ tint:Int) {
                ctx.setFillColor(color(tint))
                ctx.fill(CGRect(x:x,y:y,width:a,height:b))
            }
            func star(_ x:Int,_ y:Int,_ r:Int,_ tint:Int) {
                for j in -3...3 {
                    let u=[3,1,0,0][abs(j)]
                    rect(x-u*r,y+j*r,r*(u*2+1),r,tint)
                }
                rect(x,y,r,r,0xffffff)
            }
            func portrait(_ id:Friend,_ x:Int,_ y:Int,_ size:Int) {
                let g=PixelGrid()
                if id == .ink {inkPortrait(g)} else {cloudPortrait(g,id)}
                var ink=[(Int,Int,Int)]()
                var left=64,right = -64,bottom=111,top = -16
                for v in -16...111 {for u in -64...63 {
                    let c=g.get(u,v)
                    if c<0 {continue}
                    left=min(left,u);right=max(right,u);top=max(top,v);bottom=min(bottom,v)
                    ink.append((u,v,c))
                }}
                let u0=x-(left+right+1)*size/2,v0=y+(top+bottom-1)*size/2
                ctx.setShouldAntialias(false)
                for j in [0,1] {
                    for (u,v,c) in ink {
                        if j==0 {rect(u0+u*size-size,v0-v*size+size,size*3,size*3,0x43326f)}
                        else {rect(u0+u*size,v0-v*size,size,size,c)}
                    }
                }
            }
            if w<=64 {
                portrait(.peach,512,505,10)
            } else {
                star(242,280,15,0xffdc87);star(784,275,11,0xa1fbf7)
                star(310,186,6,0xffe6c3);star(725,377,8,0xffc6d8)
                star(191,402,6,0xffffff);star(837,452,4,0xffdf99)
                star(509,827,10,0xffed99);star(607,828,5,0xffffff);star(409,817,4,0xffefff)
                portrait(.peach,512,326,6)
                portrait(.blue,320,622,5)
                portrait(.ink,702,604,5)
            }
            let suffix=dpi==1 ? "":"@2x"
            let file="\(out)/icon_\(n)x\(n)\(suffix).png"
            try writePNG(ctx.makeImage()!,file)
        }}
    }
}
