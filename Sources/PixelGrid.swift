import Foundation
import simd

// A native 128² transparent pixel canvas, origin at the soles. The exposed color
// is 0xRRGGBB or -1 for clear. Storage is premultiplied BGRA for direct upload.
final class PixelGrid {
    static let size=128
    static let originX=64
    static let originY=111
    private(set) var words=[UInt32](repeating:0,count:128*128)
    // Reuse the badge canvas each frame. It never requests a badge of its own.
    lazy var badgeLayer:PixelGrid = PixelGrid()
    lazy var distance=[Float](repeating:0,count:83*83)
    func clear() {
        words.withUnsafeMutableBytes { buf in
            _ = memset(buf.baseAddress!,0,buf.count)
        }
    }
    @inline(__always) func dot(_ x:Int,_ y:Int,_ color:Int) {
        guard x>=(-64) && x<64 && y>=(-16) && y<=111 else {return}
        words[(111-y)*128+x+64] = color<0 ? 0 : 0xff000000 | UInt32(truncatingIfNeeded:color)
    }
    @inline(__always) func get(_ x:Int,_ y:Int)->Int {
        guard x>=(-64) && x<64 && y>=(-16) && y<=111 else {return -1}
        let c=words[(111-y)*128+x+64]
        return c==0 ? -1:Int(c&0xffffff)
    }
    @inline(__always) func span(_ l:Int,_ r:Int,_ y:Int,_ color:Int) {
        let x0=max(-64,l),x1=min(63,r)
        guard x0<=x1 && y>=(-16) && y<=111 else {return}
        let w=color<0 ? UInt32.zero:0xff000000 | UInt32(truncatingIfNeeded:color)
        let first=(111-y)*128+64+x0
        words.withUnsafeMutableBufferPointer { b in
            b.baseAddress!.advanced(by:first).update(repeating:w,count:x1-x0+1)
        }
    }
    func oval(_ x:Int,_ y:Int,_ rx:Int,_ ry:Int,_ color:Int) {
        if ry==0 { span(x-rx,x+rx,y,color); return }
        guard rx>=0 && ry>0 else {return}
        let ry1=Float(ry)+0.25
        for v in -ry...ry {
            let sy=Float(v)/ry1
            let half=Int((Float(rx)+0.35)*sqrtf(max(0,1-sy*sy)))
            span(x-half,x+half,y+v,color)
        }
    }
    func line(_ x0:Int,_ y0:Int,_ x1:Int,_ y1:Int,_ color:Int) {
        var x=x0,y=y0
        let dx=abs(x1-x0),sx=x0<x1 ? 1:-1,dy = -abs(y1-y0),sy=y0<y1 ? 1:-1
        var error=dx+dy
        while true {
            dot(x,y,color)
            if x==x1 && y==y1 { break }
            let e=2*error
            if e>=dy { error+=dy; x+=sx }
            if e<=dx { error+=dx; y+=sy }
        }
    }
    func rect(_ l:Int,_ b:Int,_ r:Int,_ t:Int,_ color:Int) {
        guard b<=t else {return}
        for y in b...t {span(l,r,y,color)}
    }
    func walk(_ x:Int,_ y:Int,_ points:[(Int,Int)],_ color:Int) {
        var a=x,b=y
        for (dx,dy) in points {line(a,b,a+dx,b+dy,color);a+=dx;b+=dy}
    }
    func poly(_ points:[(Int,Int)],_ color:Int) {
        guard let low=points.map({$0.1}).min(), let high=points.map({$0.1}).max() else {return}
        var xs=[Int]();xs.reserveCapacity(points.count)
        for y in low...high {
            xs.removeAll(keepingCapacity:true)
            var (x0,y0)=points.last!
            for (x1,y1) in points {
                if (y0<=y && y1>y)||(y1<=y && y0>y) {
                    let x=Float(x0)+Float((x1-x0)*(y-y0))/Float(y1-y0)
                    xs.append(Int(x.rounded()))
                }
                x0=x1;y0=y1
            }
            xs.sort()
            for j in stride(from:1,to:xs.count,by:2) {span(xs[j-1],xs[j],y,color)}
        }
        var (x,y)=points.last!
        for (x1,y1) in points {line(x,y,x1,y1,color);x=x1;y=y1}
    }
    // Add an outer band in a single pass, retaining one-pixel internal cutouts.
    func outline(_ color:Int, diagonals:Bool=false) {
        var candidates=[Int]()
        candidates.reserveCapacity(512)
        for y in 1..<127 {
            for x in 1..<127 {
                let i=x+128*y
                if words[i] != 0 {continue}
                var adjacent=words[i-1]|words[i+1]|words[i-128]|words[i+128]
                if diagonals {adjacent |= words[i-127]|words[i-129]|words[i+127]|words[i+129]}
                if adjacent != 0 {candidates.append(i)}
            }
        }
        let w=0xff000000 | UInt32(truncatingIfNeeded:color)
        for i in candidates { words[i]=w }
    }
}
