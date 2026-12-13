import Foundation
import simd

// Two small, independent pixel puppets. No 3-D surface, image, filter, or color
// quantization is used. Only the joint transforms are shared with the toy edition.
private struct Dye {
    let line:Int, seam:Int, dark:Int, shadow:Int, base:Int, light:Int, rim:Int, glint:Int
    static let peach = Dye(line:0x672946,seam:0xa74968,dark:0xd76a87,shadow:0xf58dac,
                           base:0xffb8ca,light:0xffdce0,rim:0xfff1e9,glint:0xfffffa)
    static let blue = Dye(line:0x151546,seam:0x292183,dark:0x3430bb,shadow:0x3b50e6,
                          base:0x3878f8,light:0x529fff,rim:0x81cdfc,glint:0xceffff)
}
private func rnd(_ v:Float) -> Int {Int(v.rounded())}
private struct Puff {
    let x:Float, y:Float, rx:Float, ry:Float
    init(_ x:Float,_ y:Float,_ rx:Float,_ ry:Float){self.x=x;self.y=y;self.rx=rx;self.ry=ry}
}
private struct Badge {
    let x:Int,y:Int
    let s: Float,c:Float, wide:Float,tall:Float
    func put(_ g:PixelGrid,_ u:Int,_ v:Int,_ color:Int) {
        let dx=Float(u)*wide,dy=Float(v)*tall
        g.dot(x+rnd(c*dx-s*dy),y+rnd(s*dx+c*dy),color)
    }
    func stamp(_ g:PixelGrid,_ tile:PixelGrid,_ w:Int,_ h:Int,clip: Bool=false) {
        let r = max(w,h)+6
        let rotX=1/max(0.001,wide),rotY=1/max(0.001,tall)
        for v in -r...r {
            for u in -r...r {
                let i=rnd((c*Float(u)+s*Float(v))*rotX)
                let j=rnd((c*Float(v)-s*Float(u))*rotY)
                if abs(i)>w || abs(j)>h {continue}
                let ink=tile.get(i,32+j)
                if ink>=0 && (!clip || g.get(x+u,y+v) >= 0) {g.dot(x+u,y+v,ink)}
            }
        }
    }
}
private extension PixelGrid {
    func star(_ x:Int,_ y:Int,_ radius:Int,_ c:Int,_ center:Int) {
        line(x,y-radius,x,y+radius,c)
        span(x-radius,x+radius,y,c)
        if radius>2 { rect(x-1,y-1,x+1,y+1,c) }
        dot(x,y,center)
    }
    func stampStroke(_ x:Int,_ y:Int,_ x1:Int,_ y1:Int,_ c:Int) {
        line(x,y,x1,y1,c);line(x,y-1,x1,y1-1,c)
    }
}
// Every band and highlight is authored in palette space. Four-neighbour outlines
// and small forms stay exactly one source pixel wide, even at 4× display scale.
private struct PixelCloud {
    // Both cosine terms are tied to the local integer cell. Build them once
    // without quantizing pose or time, for identical palette thresholds.
    private static let crown:[Float] = {
        var table=[Float](repeating:0,count:83*83)
        for v in -36...36 {for u in -39...39 {
            let x=Float(u),y=Float(v)
            table[(v+41)*83+41+u]=3.6*cosf(x*0.235)+1.1*cosf((abs(x)+y)*0.21)
        }}
        return table
    }()
    let g:PixelGrid,blue:Bool,d:Dye,p:Pose,bones:[Mat]
    init(_ surface:PixelGrid,_ actor:Friend,_ pose:Pose,_ yaw:Float,_ elevation:Float) {
        blue = actor == .blue; d=blue ? .blue:.peach
        g=surface;p=pose
        let view=pivot(V(0,78,0),RX(elevation))*RY(yaw)
        bones=posePlush(pose,actor).map {view*$0}
    }
    func limb(_ a:V,_ z:V,_ radius:Float,_ cream:Bool=false,_ shade:Int=0) {
        let x0=min(rnd(a.x),rnd(z.x))-8, x1=max(rnd(a.x),rnd(z.x))+8
        let y0=min(rnd(a.y),rnd(z.y))-8, y1=max(rnd(a.y),rnd(z.y))+8
        let dx=z.x-a.x,dy=z.y-a.y
        let inv=1/max(0.01,dx*dx+dy*dy)
        for y in y0...y1 {
            for x in x0...x1 {
                let xx=Float(x)-a.x,yy=Float(y)-a.y
                let t=clamp((xx*dx+yy*dy)*inv)
                let u=xx-t*dx,v=yy-t*dy
                let rr=radius+0.55*t
                let l=u*u+v*v
                if l>rr*rr { continue }
                let edge=l/rr
                let light=v-0.72*u+1.45*t-Float(shade)
                var col:Int
                if edge>rr-1.73 {col=d.line}
                else if light < -2.65 || edge>rr-2.70 && light<1 {col=d.dark}
                else if light < -0.65 {col=d.shadow}
                else if light < 1.75 {col=d.base}
                else if light < 4.1 {col=d.light}
                else {col=d.rim}
                if cream && t>0.56 && edge<rr-2 && light > 0 {
                    col=light>3 ? d.glint:d.rim
                }
                g.dot(x,y,col)
            }
        }
        let x=rnd(z.x),y=rnd(z.y)
        if shade==0 {
            g.span(x-3,x-2,y+2,d.glint)
            if blue {g.dot(x-3,y+1,d.rim)}
        }
    }
    func shoe(_ q:V,_ s:Int,_ far:Bool) {
        let x=rnd(q.x),y=max(4,rnd(q.y)-1)
        g.oval(x,y,7,4,d.line);g.span(x-5,x+5,y-3,d.line)
        g.span(x-5,x+5,y-4,d.line)
        g.oval(x,y,6,3,d.seam)
        g.rect(x-5,y-3,x+5,y+1,d.dark)
        g.oval(x,y+1,6,2,far ? d.shadow:d.base)
        g.span(x-4,x+4,y-1,d.shadow);g.span(x-5,x+3,y-2,d.shadow)
        g.span(x-4,x+3,y+2,d.light)
        g.span(x-3,x+2,y+3,d.base)
        g.span(x-5,x+3,y+1,blue ? d.light:d.rim)
        g.span(x-4,x+2,y,blue ? d.base:d.rim)
        g.span(x-4,x-2,y+1,blue ? d.rim:d.glint)
        g.dot(x-4,y,d.rim)
        g.dot(x+4*s,y-1,d.base)
    }
    func torso(_ root:V, _ forward:V) {
        let x=rnd(root.x),y=rnd(root.y)
        let bellyHeight=max(7,rnd(13.8*simd_length(bones[0].direction(V(0,1,0)))))
        let r=14+rnd(p.crouch*2.5)
        g.oval(x,y,r,bellyHeight,d.line)
        g.oval(x,y,r-1,bellyHeight-1,d.seam)
        g.oval(x,y+1,r-1,bellyHeight-2,d.dark)
        g.oval(x,y+1,r-2,bellyHeight-3,d.shadow)
        g.oval(x-1,y+1,r-3,bellyHeight-4,d.base)
        let dx=rnd(7*forward.x),dy=rnd(4*forward.y)
        let width=max(2,rnd(8*abs(forward.z)))
        if forward.z>0.19 {
            g.oval(x+dx,y-2+dy,width,max(4,bellyHeight-7),d.light)
            g.span(x+dx-width/2,x+dx+width/2,y-7+dy,d.base)
            if blue {
                let a=x+dx,k=y-1+dy
                g.star(a,k-1,4,d.dark,d.dark)
                g.star(a,k,4,0x44eafa,0xffffff)
                g.star(a,k,2,0xeaffff,0xffffff)
                g.dot(a+3,k+2,0x93e9fe)
            } else if forward.z>0.50 {
                let a=x+dx,k=y-2+dy
                g.span(a-2,a-1,k+2,0xff96ac);g.span(a+1,a+2,k+2,0xff96ac)
                g.span(a-3,a+3,k+1,0xff90a6);g.span(a-2,a+2,k,0xff819c)
                g.span(a-1,a+1,k-1,0xf47192);g.dot(a,k-2,d.dark);g.dot(a-2,k+1,d.glint)
            }
        }
        g.dot(x-r+3,y-1,d.light)
        g.dot(x-r+4,y-3,d.light)
    }
    func cloud(_ root:V,_ mat:Mat,_ facing:V) {
        let cx=rnd(root.x),cy=rnd(root.y)
        let pitch=facing.y
        let scX=0.84+0.16*abs(facing.z)
        let sx=simd_length(mat.direction(V(1,0,0)))
        let sy=simd_length(mat.direction(V(0,1,0)))
        let tilt=clamp(atan2(mat.columns.0.y,abs(mat.columns.0.x)),-0.56,0.56)
        let st=sin(tilt),ct=cos(tilt)
        let skeleton:[Puff]
        if blue {
            skeleton=[Puff(0,0,27,21),Puff(0,14,15,12.3),Puff(18,8,14.85,12.85),
                      Puff(18,-8,14.85,12.85),Puff(0,-13,15,12.3),Puff(-18,-8,14.85,12.85),Puff(-18,8,14.85,12.85)]
        } else {
            skeleton=[Puff(0,-3,26,20),Puff(0,11,17.35,16.35),Puff(-18,3,16.35,14.35),
                      Puff(18,3,16.35,14.35),Puff(-17,-11,14.74,12.54),Puff(17,-11,14.74,12.54)]
        }
        var lobes=[Puff]();lobes.reserveCapacity(7)
        for k in skeleton {
            let x=k.x*scX*sx,y=k.y*sy
            lobes.append(Puff(Float(rnd(ct*x-st*y)),Float(rnd(st*x+ct*y)),k.rx*sx*(0.91+scX*0.09)+0.19,k.ry*sy+0.19))
        }
        // Rasterize the cloud as a union of carefully stepped shapes. A directional
        // bevel, broken bands and color clusters define individual tufts.
        let reach=41
        let side=2*reach+1
        var distance=[Float]()
        swap(&distance,&g.distance)
        distance.withUnsafeMutableBufferPointer {$0.baseAddress!.update(repeating:-100,count:$0.count)}
        defer {swap(&distance,&g.distance)}
        for k in lobes {
            let minX=max(-reach,rnd(k.x-k.rx-2)),maxX=min(reach,rnd(k.x+k.rx+2))
            let minY=max(-reach,rnd(k.y-k.ry-2)),maxY=min(reach,rnd(k.y+k.ry+2))
            let scale=min(k.rx,k.ry)*0.5
            for v in minY...maxY {
                let yy=(Float(v)-k.y)/k.ry
                let base=(v+reach)*side+reach
                for u in minX...maxX {
                    let xx=(Float(u)-k.x)/k.rx
                    let f=(1-xx*xx-yy*yy)*scale
                    distance[base+u]=max(f,distance[base+u])
                }
            }
        }
        for v in -36...36 {
            let base=(v+reach)*side+reach
            for u in -39...39 {
                let i=base+u,e=distance[i]
                if e < 0 {
                    if distance[i-1]>=0 || distance[i+1]>=0 || distance[i+side]>=0 || distance[i-side]>=0 { g.dot(cx+u,cy+v,d.line) }
                    continue
                }
                let x=Float(u),y=Float(v)
                let stripe=(u&1)==0 && (v&1)==0
                let cap=e<0.93
                let sun=distance[i+side-1]<e-0.24
                let fall=distance[i-side+1]<e-0.20
                let local=(distance[i-1]-distance[i+1])*0.47+(distance[i+side]-distance[i-side])*0.46
                let t=clamp(abs(x-3)/34)
                let crown=Self.crown[i]
                let height:Float = y-5*pitch+t*t*7+crown*0.56
                let value=height*0.76-4.5*local+min(e,4)*0.88
                var col=d.base
                if cap {
                    col=sun ? d.light:(fall ? d.seam:d.dark)
                } else if e<2.1 && fall {col=d.dark}
                else if e<3.4 && fall {col=d.shadow}
                else if value < -10 {col=stripe && e>4.7 ? d.shadow:d.dark}
                else if value < -5.4 {col=d.shadow}
                else if value < 1.5 {col=d.base}
                else if value < 5.8 {col=blue ? d.base:d.light}
                else if value < 11 {col=blue ? d.light:d.rim}
                else { col=blue ? d.light:d.rim }
                if sun && e>=1 && e<3.1 && height > -9 {col=d.rim}
                if sun && e>1 && e<2.4 && height>9 {col=d.glint}
                if !blue && e>3.6 && value>12 && local < -0.52 {col=d.glint}
                if !blue && value < -5.8 && e>5.3 && !fall {col=d.base}
                if blue && height>12 && e>2 && e<4.5 && !fall {col=d.rim}
                if e>2.3 && e<4.2 && fall && stripe { col = value < -6 ? d.dark:d.shadow }
                if !blue && value < -6 && e>3.4 && e<6.1 && x < -6 && stripe {col=d.base}
                if !blue && e>3 && (value>6 || value > 1.5 && sun) {
                    if height>10 && (local < -0.17 || e<5) {col=d.glint}
                    else {col=d.rim}
                }
                if e<2.2 && e>0.6 && !sun && !fall && abs(u)>25 {col=d.base}
                if blue && e>4 && height < -5 && value < -7 && !fall && stripe {col=d.shadow}
                g.dot(cx+u,cy+v,col)
            }
        }
        // Small asymmetrical highlights follow their own lobe rather than the face.
        for j in 1..<lobes.count {
            let k=lobes[j]
            let x=cx+rnd(k.x-k.rx*0.48),y=cy+rnd(k.y+k.ry*0.61)
            if j==1 || j==(blue ? 6:2) || j==3 && !blue {
                let gleam=blue ? d.glint:0xffffff
                g.span(x,x+2,y,gleam);g.span(x-1,x,y-1,gleam)
                g.dot(x+4,y+1,gleam)
                g.dot(x-2,y-3,d.rim)
                if blue {g.span(x+1,x+3,y-1,d.rim)}
            }
        }
    }
    func face(_ center:V,_ m:Mat,_ n:V) {
        guard n.z > -0.09 else {return}
        let tilt=clamp(atan2(m.columns.0.y,abs(m.columns.0.x)),-0.54,0.54)
        let faceX=rnd(center.x+n.x*(blue ? 16.5:19.8)),faceY=rnd(center.y+n.y*(blue ? 15.5:19.2))
        let wide=0.17+0.83*max(0,n.z)/max(0.55,sqrtf(n.x*n.x+n.z*n.z))
        let tall=1-0.51*n.y*n.y
        let badge=Badge(x:faceX,y:faceY,s:sin(tilt),c:cos(tilt),wide:wide,tall:tall)
        let canvas=g.badgeLayer;canvas.clear()
        if blue {blueEmblem(canvas)}
        else {peachEmblem(canvas)}
        badge.stamp(g,canvas,27,17,clip:true)
    }
    func peachEmblem(_ k:PixelGrid) {
        let cocoa=0x471e31,brown=0x712e42
        for s in [-1,1] {
            let x=16*s
            let high:Int=p.blush>0.4 ? 0xff6388:0xff91ae
            k.oval(x,24,6,3,0xffafbd)
            k.oval(x,24,5,2,high)
            for i in 0..<3 {k.line(x-4+i*3,23,x-3+i*3,25,0xf45985)}
            k.dot(x-2,26,0xfff4df)
            let b=38+rnd(1.2*p.smile+1.3*p.mouth-p.blink)
            k.span(s*8-2,s*8+2,b,cocoa)
            if p.smile < -0.3 {k.dot(s*8-2*s,b+1,cocoa);k.dot(s*8+s,b-1,cocoa)}
            else { k.span(s*8-2,s*8+1,b+1,brown) }
        }
        let blink=p.blink
        if blink>0.73 {
            k.stampStroke(-12,30,-9,32,cocoa);k.stampStroke(-9,32,-5,30,cocoa)
        } else {
            let h=max(1,4-rnd(3*blink))
            k.oval(-9,31,4,h,cocoa)
            k.oval(-9,31,3,max(1,h-1),0x32182b)
            k.span(-11,-8,32-h,brown)
            if h>=3 { k.dot(-11,30,0xa55052);k.dot(-7,33,0xffe4da);k.rect(-9,32,-8,33,0xffffff);k.dot(-11,29,d.glint) }
            else { k.dot(-7,30,d.glint) }
        }
        k.stampStroke(6,32,11,35-rnd(1.2*blink),cocoa)
        k.stampStroke(6,32,10,30+rnd(blink),cocoa)
        k.span(10,12,30+rnd(blink),cocoa)
        let y=26
        if p.mouth>0.28 {
            let h=max(1,rnd(3*p.mouth))
            k.oval(0,y,4,h,cocoa);k.span(-2,2,y+h,0x703045)
            k.oval(0,y-1,2,max(0,h-2),0xff718a)
            k.span(-1,0,y-1,0xffacac)
        } else if p.smile < -0.25 {
            k.walk(-3,y-2,[(1,2),(1,1),(2,0),(1,-1),(1,-2)],cocoa)
        } else {
            k.walk(-4,y+1,[(0,-1),(2,-2),(4,0),(2,2),(0,1)],cocoa)
            k.span(-3,-2,y-1,cocoa);k.span(2,3,y-1,cocoa)
            k.span(-4,-3,y,cocoa);k.span(3,4,y,cocoa)
            k.span(-2,2,y-3,0xbc526d);k.dot(-3,y-2,cocoa);k.dot(3,y-2,cocoa)
        }
    }
    func blueEmblem(_ k:PixelGrid) {
        let y=31
        let sizes=[22,22,22,22,22,22,21,21,21,20,20,19,18,16,13]
        for j in -14...14 {
            let n=sizes[abs(j)]
            k.span(-n-1,n+1,y+j,0x302783)
            k.span(-n,n,y+j,0x18205e)
            if abs(j)<14 {
                let w=max(0,sizes[abs(j)+1]-1)
                k.span(-w,w,y+j,j>8 ? 0x333b85:j < -8 ? 0x1e327c:0x15133d)
                if j>7 {k.span(-w+3,w-3,y+j,0x1b235b)}
            }
            if abs(j)<11 {
                k.dot(-n,y+j,0x8279ff)
                k.dot(n,y+j,j<0 ? 0x1a226a:0x6460ee)
            }
        }
        k.span(-13,13,y-15,0x312796)
        k.span(-13,13,y+14,0x555eea);k.span(-11,8,y+13,0x303984)
        k.span(-12,-7,y+11,0x657ccc);k.span(-15,-13,y+10,0x5562b4)
        k.span(-5,-4,y+11,0x657ccc)
        k.span(3,10,y-13,0x3366cc)
        for s in [-1,1] {
            let x=16*s
            k.oval(x,y-7,4,2,0x58296a)
            for a in [-2,0,2] {
                k.line(x+a-1,y-8,x+a,y-6,0xff749f);k.dot(x+a,y-6,0xffbfbd)
            }
        }
        let ice=0xc0fffc,cyan=0x34efff,bl=0x2877d7
        let t=rnd(p.lookX*1.55),l=rnd(p.lookY*1.12)
        let h=rnd((1-p.blink)*5.4)
        let r=y+l
        if h<=1 {
            k.rect(-12+t,r-2,-5+t,r,bl);k.rect(-11+t,r-1,-5+t,r,cyan)
            k.span(-11+t,-6+t,r,ice)
        } else {
            for a in -h...h {
                let x = -5+t-rnd(Float(abs(a))*5.3/Float(h))
                k.span(x-2,x+2,r+a,bl)
                k.span(x-1,x+1,r+a,cyan)
                k.dot(x,r+a,ice)
            }
            k.span(-11+t,-9+t,r+h+1,cyan)
            k.span(-11+t,-9+t,r-h-1,cyan)
        }
        let yy=r-5+rnd(4.7*p.blink+max(0,p.smile)*1.8*(1-p.blink))
        k.rect(1+t,yy-2,11+t,yy+1,bl);k.rect(2+t,yy-1,10+t,yy+1,cyan)
        k.span(2+t,10+t,yy,ice)
        if p.power>0.21 {k.dot(13,r+9,0x61c9ff);k.span(9,11,r+9,0x55bcff)}
    }
    func paint() {
        let body=bones[0].point(.zero)*0.5,head=bones[1].point(.zero)*0.5
        let n=simd_normalize(bones[1].direction(V(0,0,1)))
        let forward=simd_normalize(bones[0].direction(V(0,0,1)))
        let far=bones[4].columns.3.z < bones[5].columns.3.z ? 0:1
        let order=[far,1-far]
        let shoulder=(2...3).map{bones[$0].point(V(0,-4,0))*0.5}
        let hands=(2...3).map{bones[$0].point(V(0,-25.5,0))*0.5}
        let front=order.filter {hands[$0].z > body.z+5.3}
        for i in order where !front.contains(i) {limb(shoulder[i],hands[i],5.3,!blue,2)}
        for i in order {
            let hip=bones[4+i].point(.zero)*0.5,toe=bones[6+i].point(V(0,0,3))*0.5
            limb(hip,toe,5.75,false,2)
            if toe.z<body.z+4 {shoe(toe,i==0 ? -1:1,i==far)}
        }
        torso(body,forward)
        for i in order {
            let toe=bones[6+i].point(V(0,0,3))*0.5
            if toe.z>=body.z+4 {shoe(toe,i==0 ? -1:1,false)}
        }
        for i in front where hands[i].z < body.z+12.5 {limb(shoulder[i],hands[i],5.2,!blue)}
        cloud(head,bones[1],n)
        face(head,bones[1],n)
        for i in front where hands[i].z>=body.z+12.5 {limb(shoulder[i],hands[i],5.2,!blue)}
    }
}
func drawPixelCloud(_ g:PixelGrid,_ id:Friend,_ p:Pose,yaw:Float,elevation:Float) {
    PixelCloud(g,id,p,yaw,elevation).paint()
}

#if MAKE_ICON
func cloudPortrait(_ g:PixelGrid,_ actor:Friend) {
    let cloud=PixelCloud(g,actor,Pose(),0,0)
    let m=cloud.bones[1],center=m.point(.zero)*0.5
    let n=simd_normalize(m.direction(V(0,0,1)))
    cloud.cloud(center,m,n)
    cloud.face(center,m,n)
}
#endif
