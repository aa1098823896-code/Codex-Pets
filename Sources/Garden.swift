import Foundation
import simd

// Evening at 星屿湾. One deterministic 384 by 216 design; dusk, water, and
// the gardens live on the same pixel grid as the foreground characters.
final class Garden {
    static let width=384,height=216
    private(set) var board=[UInt32](repeating:0,count:width*height)
    private var seed:UInt32=0x916B22
    private func dice(_ n:Int)->Int {
        seed=seed &* 1664525 &+ 1013904223
        return Int(seed>>12)%n
    }
    private func mix(_ a:Int,_ b:Int,_ u:Float)->Int {
        let q=(rgb(a)+(rgb(b)-rgb(a))*clamp(u))*255+0.5
        return (Int(q.x)<<16)|(Int(q.y)<<8)|Int(q.z)
    }
    @inline(__always) private func dot(_ x:Int,_ y:Int,_ color:Int) {
        if x>=0 && y>=0 && x<384 && y<216 {board[y*384+x]=0xff000000|UInt32(color)}
    }
    private func bar(_ x:Int,_ y:Int,_ width:Int,_ color:Int) {
        if width<=0 || y<0 || y>=216 {return}
        let l=max(0,x),r=min(384,x+width)
        if l<r {for u in l..<r {dot(u,y,color)}}
    }
    private func disc(_ x:Int,_ y:Int,_ rx:Int,_ ry:Int,_ c:Int) {
        for j in -ry...ry {
            let f=Float(j)/(Float(ry)+0.29)
            let w=Int((Float(rx)+0.31)*sqrtf(max(0,1-f*f)))
            bar(x-w,y+j,2*w+1,c)
        }
    }
    private func star(_ x:Int,_ y:Int,_ n:Int,_ c:Int) {
        dot(x,y,c)
        if n>0 {
            for j in 1...n {dot(x+j,y,c);dot(x-j,y,c);dot(x,y+j,c);dot(x,y-j,c)}
            if n>2 {bar(x-1,y-1,3,c);bar(x-1,y+1,3,c)}
        }
    }
    private func sky() {
        let tones=[0x4a54af,0x746dda,0xb594e2,0xe8acda,0xffc9ae,0xffedb6]
        for y in 0...149 {
            let fy=Float(y/2*2)*5/144
            let j=min(4,Int(fy))
            let color=mix(tones[j],tones[j+1],fy-Float(j))
            bar(0,y,384,color)
        }
        for _ in 0..<110 {
            let x=dice(384),y=dice(97)
            star(x,y,dice(12)<2 ? 1:0,[0xaaa4f8,0xfce4d9,0xfffcdf,0xc7b3fa][dice(4)])
        }
        for (x,y,r) in [(42,28,2),(108,51,1),(149,20,3),(223,43,2),(321,17,1),(351,58,2),(34,81,2),(197,24,1)] {
            star(x,y,r,0xfff0ce);dot(x+2,y+2,0xffd9b1)
        }
        // Hand-cut crescent with an amber rim.
        for j in -17...17 {for i in -17...17 {
            let d=i*i+j*j
            let inside=(i-6)*(i-6)+(j+6)*(j+6)
            if d<=272 && inside>=230 {
                let c=d>236 || inside<260 ? 0xffcc9a:(j>8 ? 0xffdfae:0xfff6ca)
                dot(270+i,37+j,c)
            }
        }}
        star(278,32,3,0xfff5b6);star(285,21,1,0xffdbad)
        // A very faint comet across the upper left.
        for i in 0..<37 {
            let y=41-i*3/7
            bar(92+i,y,2,mix(0xfff2ca,0x8a7bde,Float(i)/38))
        }
        star(92,41,2,0xfff4dc)
    }
    private func bank(_ x:Int,_ y:Int,_ n:Int,_ f:Float) {
        let light=mix(0xffdcce,0xffefbf,f*0.66)
        let face=mix(0xe89acb,0xffcda9,f)
        let base=mix(0x9d80d5,0xde9bc3,f)
        let mid=mix(0xcf8bd4,0xf4b4bf,f)
        for j in 0..<n {
            let dx=x+12*j
            let size=8+dice(11)
            disc(dx,y-size/2,size,size*2/3,light)
            disc(dx-2,y-size/2+2,size,size*2/3,face)
            disc(dx-4,y-1,size+2,size/2+1,mid)
            disc(dx-5,y+3,size+1,size/3,base)
            if j%2==0 {bar(dx-10,y-6,size+4,light)}
        }
        bar(x-20,y+7,n*12+16,mid);bar(x-10,y+9,n*10,face)
        for _ in 0..<7 {bar(x-28+dice(n*12+35),y-4+dice(16),4+dice(15),dice(2)==0 ? base:face)}
    }
    private func hills() {
        bank(-6,69,6,0.19);bank(324,62,7,0.12);bank(100,99,6,0.63)
        bank(210,110,10,0.87);bank(-10,116,12,0.95);bank(316,122,7,0.95)
        for k in 0..<3 {
            let tint=[0xc18bbf,0x8d75bb,0x5960a4][k]
            let light=[0xe19bc2,0xb889ca,0x8871b7][k]
            var last=190
            for x in 0..<384 {
                let a=Float(x+k*55)
                let slope=sin(a*0.055)+0.36*sin(a*0.186)+0.14*sin(a*0.47)
                let range=Float(9-k*2)+5*abs(Float(x-192))/192
                let y=Int(Float(126+9*k)+slope*range)-max(0,45-min(x,383-x))/3
                for v in y...max(y,158) {dot(x,v,tint)}
                if last>y {bar(x,y,2,light);if dice(3)==0 {dot(x,y+2,light)}}
                if k==2 && dice(5)==0 {
                    let n=2+dice(7)
                    for w in 0..<n {bar(x-w/4,y-n+w,1+2*(w/4),tint)}
                }
                last=y
            }
        }
        // River, silver reflections and lights on the shore.
        for y in 148...178 {
            let n=Float(y-148)/32
            let dark=mix(0x9387db,0x4a77b2,n)
            let light=mix(0xffbbbd,0x9393d8,n)
            for x in 0..<384 {
                let w=1-abs(Float(x-244))/118
                dot(x,y,mix(dark,light,w))
            }
            for _ in 0..<22 {
                let x=dice(384)
                bar(x,y,2+dice(10),abs(x-248)<40 ? 0xffd5b4:0xbbace9)
            }
        }
        for i in 0..<64 {
            let x=dice(384),y=149-dice(3)
            bar(x,y,1+dice(3),i%3==0 ? 0xffdf98:0xad9bda)
        }
    }
    private func leafCluster(_ x:Int,_ y:Int,_ size:Int,_ shades:[Int]) {
        disc(x,y,size,size*3/4,shades[0])
        for _ in 0..<(size*2) {
            let dx=dice(size*2)-size,dy=dice(size)-size/2
            if dx*dx+dy*dy>size*size {continue}
            let c=shades[min(3,max(0,1-dy*3/size+dice(2)))]
            disc(x+dx,y+dy,1+dice(4),1+dice(3),c)
        }
        for _ in 0..<size {bar(x+dice(2*size)-size,y-size/2+dice(4),1+dice(3),shades[3])}
    }
    private func flower(_ x:Int,_ y:Int,_ h:Int,_ tint:Int,_ center:Int) {
        for k in 0..<h {dot(x,y-k,0x224e62)}
        bar(x+1,y-2,2,0x9cca81);dot(x+3,y-3,0x9cca81)
        bar(x-2,y-3,2,0x84b97d);dot(x-3,y-4,0x84b97d)
        let r=y-h
        if h>7 {
            for k in [-1,1] {
                bar(x+k*2-1,r,3,tint);bar(x-1,r+k*2,3,tint)
                bar(x+k*2-1,r+k,2,tint)
            }
            disc(x,r,1,1,center);dot(x-1,r-1,0xfff9cd)
        } else {
            star(x,r,1,tint);dot(x,r,center)
        }
    }
    private func meadow() {
        for side in [0,1] {
            let base=side==0 ? -3:371
            for j in 0..<5 {
                let x=base+(side==0 ? 1:-1)*(j*8)
                let y=141+5*j
                leafCluster(x,y,17-j,[0x343f79,0x416e88,0x598c8d,0x76bc9f])
            }
        }
        for x in 0..<384 {
            let a=Float(x)
            let ground=159+Int(3*sin(a*0.036)+1.7*cos(a*0.066))
            for y in ground...215 {
                let n=Float(y-ground)
                let lit=mix(0xacc883,0x5db499,n/19)
                let shade=mix(0x5db499,0x235371,(n-19)/29)
                let color=n<3 ? 0xd3dc89:(n<19 ? lit:shade)
                dot(x,y,color)
            }
            if dice(3)==0 {bar(x,ground-dice(4),2,0xd3dc89);dot(x,ground-1,0xcfe89c)}
        }
        for _ in 0..<680 {
            let x=dice(384),y=164+dice(46)
            let c=y<182 ? [0x83ba87,0x91cc91,0xc7d481,0x5fa78e][dice(4)]:[0x488b7f,0x497c83,0x2c696e,0x7cbd86][dice(4)]
            bar(x,y,1+dice(5),c)
            if dice(4)==1 {bar(x+1,y-1,1,c);dot(x-1,y-2,c)}
        }
        for _ in 0..<20 {
            let x=dice(384)
            if min(x,383-x)<33 || abs(x-133)<13 || abs(x-252)<11 {
                flower(x,171+dice(5),3+dice(3),0xfff3ce,0xffad69)
            }
        }
        let shades=[0x152f53,0x21536c,0x327279,0x59978b]
        for j in 0..<22 {
            let x=j*19+dice(7)
            let rise=max(0,54-min(x,383-x))*28/54
            leafCluster(x,220-rise,15+dice(8),shades)
        }
        let bouquet=[0xffecba,0xfe9b9e,0xffc494,0xe8b4ff,0xffffda]
        for _ in 0..<59 {
            let x=dice(384)
            let y=202+dice(19)-max(0,49-min(x,383-x))/2
            flower(x,y,4+dice(9),bouquet[dice(5)],0xe87b5a)
        }
        for _ in 0..<43 {
            let x=dice(384),y=187+dice(22)
            bar(x,y,1+dice(3),0x98ce8e)
            if dice(2)==0 {dot(x+1,y-1,0xffdd8a)}
        }
        for (x,y) in [(26,156),(45,170),(117,168),(156,187),(233,161),(286,177),(362,151)] {
            star(x,y,1,0xffec98);dot(x,y,0xfffcd2)
        }
    }
    init(){sky();hills();meadow()}
}
