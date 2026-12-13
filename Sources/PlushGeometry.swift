import Foundation
import simd

// All surfaces, embroidery, and individual fibers are synthesized at startup.
struct Seed {
    var bits: UInt64
    mutating func uniform() -> Float {
        bits = bits &* 6364136223846793005 &+ 1442695040888963407
        let x = UInt32(truncatingIfNeeded: ((bits >> 18) ^ bits) >> 27)
        let r = UInt32(bits >> 59)
        return Float((x >> r) | (x << ((0 &- r) & 31))) * 2.3283064e-10
    }
    mutating func sym() -> Float { uniform()*2-1 }
}
func unit(_ x:V, _ fallback:V = V(0,1,0))->V {
    let d=simd_length_squared(x)
    return d>1e-12 ? x/sqrtf(d) : fallback
}
func signedPow(_ x:Float,_ power:Float)->Float {
    (x<0 ? -1:1)*powf(abs(x),power)
}
func gaussian(_ dx:Float, _ dy:Float, _ w:Float, _ h:Float)->Float {
    let u=dx/w, v=dy/h
    return expf(-u*u-v*v)
}
struct Lobe {
    let center: V
    let inv: V
    let r: Float
    let rounding: Float
    init(_ p:V,_ radii:V,_ k:Float) {
        center=p; inv=V(repeating:1)/radii; r=radii.min(); rounding=k
    }
}
struct Cloud {
    let blue: Bool
    let lobes: [Lobe]
    init(_ blue:Bool) {
        self.blue=blue
        if blue {
            // Six padded, overlapping petals around the same central axis as the terminal.
            var list=[Lobe(V(0,-1,1),V(54,44,41),4)]
            for j in 0..<6 {
                let a=(Float(j)*60+30)*Float.pi/180
                let r:Float = j%3==1 ? 0.99 : 1
                list.append(Lobe(V(43*cos(a),27*sin(a)+2.0,-0.5),V(27.4*r,24.75*r,31),5))
            }
            lobes=list
        } else {
            lobes = [
                Lobe(V(0,-3,3),V(50,40,38),7), Lobe(V(0,18,-2),V(35.2,34,36),4.2),
                Lobe(V(-36,7,-2),V(30.5,27.5,31.5),4.4),Lobe(V(36,7,-2),V(30.5,27.5,31.5),4.4),
                Lobe(V(-34,-19,-4),V(29.5,26,31),4.2),Lobe(V(34,-19,-4),V(29.5,26,31),4.2),
                Lobe(V(0,-14,0),V(41,31,37),4.5)
            ]
        }
    }
    @inline(__always) func sdf(_ q:V)->Float {
        var d:Float=1000
        for l in lobes {
            let e=(simd_length((q-l.center)*l.inv)-1)*l.r
            let h=max(0,l.rounding-abs(e-d))
            d=min(d,e)-h*h/(4*l.rounding)
        }
        return d
    }
    func along(_ dir: V)->V {
        var a:Float=24,b:Float=84
        for _ in 0..<16 {
            let r=0.5*(a+b)
            if sdf(r*dir) < 0 { a=r } else { b=r }
        }
        return dir*(0.5*(a+b))
    }
    func normal(_ p:V)->V {
        let x=V(0.35,0,0),y=V(0,0.35,0),z=V(0,0,0.35)
        return unit(V(sdf(p+x)-sdf(p-x),sdf(p+y)-sdf(p-y),sdf(p+z)-sdf(p-z)))
    }
    func front(_ x:Float, _ y:Float)->Float {
        var a:Float=0,b:Float=50
        for _ in 0..<15 {
            let r=(a+b)*0.5
            if sdf(V(x,y,r)) < 0 { a=r } else { b=r }
        }
        return (a+b)*0.5
    }
}

struct Weave {
    var length:Float
    var width:Float
    var density:Float
    var down:Float
    var head = false
}
final class PlushBuilder {
    let blue:Bool
    let cloud:Cloud
    var mesh=Mesh()
    var hairs=[Fiber]()
    var rng=Seed(bits:0x61c01a9a7)
    var coat:Weave {
        blue ? Weave(length:3.05,width:0.308,density:1.46,down:0.33) :
            Weave(length:2.12,width:0.245,density:1.80,down:0.2)
    }
    init(_ blue:Bool) {
        self.blue=blue; cloud=Cloud(blue)
        mesh.vertices.reserveCapacity(38000)
        mesh.indices.reserveCapacity(220000)
        hairs.reserveCapacity(128000)
    }

    // Distribute by the actual area of each triangle. The hairs are shuffled once so any
    // prefix of the buffer is a spatially uniform lower-density level of detail.
    func fur(from start:Int, _ style:Weave) {
        let count=mesh.indices.count
        for k in stride(from:start,to:count,by:3) {
            let a=mesh.vertices[Int(mesh.indices[k])]
            let b=mesh.vertices[Int(mesh.indices[k+1])]
            let c=mesh.vertices[Int(mesh.indices[k+2])]
            let ab=b.position-a.position, ac=c.position-a.position
            let area=0.5*simd_length(simd_cross(ab.xyz,ac.xyz))
            let n=Int(area*style.density+rng.uniform())
            for _ in 0..<n {
                var u=rng.uniform(), v=rng.uniform()
                if u+v>1 { u=1-u; v=1-v }
                let p=a.position+ab*u+ac*v
                let norm=unit(a.normal.xyz+(b.normal.xyz-a.normal.xyz)*u+(c.normal.xyz-a.normal.xyz)*v)
                var dye=a.pigment+(b.pigment-a.pigment)*u+(c.pigment-a.pigment)*v
                // Grooming projected onto the local tangent plane. Slow waves make tufts.
                let wave=sin(p.x*0.227+p.y*0.149+1.3*sin(p.z*0.33))
                let tuft=cos(p.y*0.327-p.x*0.081+0.72*cos(p.z*0.3))
                var groom=V(0.32*wave,-style.down+0.22*tuft,0.19*wave*tuft)
                groom += V(rng.sym(),rng.sym(),rng.sym())*0.34
                groom -= norm*simd_dot(norm,groom)
                var len=style.length*(0.72+0.43*rng.uniform()+0.09*wave*tuft)
                if rng.uniform()<0.047 {len*=1+0.43*rng.uniform()}
                let variation: Float=blue ? 0.115 : 0.066
                let shade=1+variation*(rng.sym()+0.21*wave+0.29*tuft)
                dye *= F4(shade,shade,shade,1)
                if style.head && p.z>13 {
                    if blue {
                        let inside=powf(abs(p.x)/44,3.15)+powf(abs(p.y+3)/27,3.15)
                        if inside<0.92 {continue}
                        len*=0.38+0.62*smooth(0.97,1.38,inside)
                    } else {
                        len*=0.45+0.55*smooth(0,21,abs(p.x)-17+abs(p.y)*0.45)
                    }
                }
                let offset=(norm+groom)*len
                let width=style.width*(0.65+0.7*rng.uniform())
                let root=p.xyz-0.12*norm
                hairs.append(Fiber(root:F4(root,p.w),offset:F4(offset,width),
                                   normal:F4(norm,rng.sym()),pigment:dye))
            }
        }
    }
    func finish()->Artwork {
        if hairs.count>1 {
            for i in (1..<hairs.count).reversed() {
                hairs.swapAt(i,min(i,Int(rng.uniform()*Float(i+1))))
            }
        }
        return Artwork(mesh:mesh,hairs:hairs)
    }

    func patch(_ b:Int, _ mat:Surface, _ nx:Int, _ ny:Int, weave:Weave?=nil,
               _ sample:(Float,Float)->(V,V,V,Float)) {
        let base=mesh.vertices.count,start=mesh.indices.count
        for j in 0...ny {
            for i in 0...nx {
                let (p,n,c,ao)=sample(Float(i)/Float(nx),Float(j)/Float(ny))
                mesh.vertices.append(Vertex(p,n,c,b,mat,ao))
                if i>0 && j>0 {
                    let top=base+j*(nx+1)+i
                    mesh.quad(top-nx-2,top-nx-1,top,top-1)
                }
            }
        }
        if let style=weave {fur(from:start,style)}
    }
    func bulb(_ bone:Int, _ center:V, _ r:V, _ color:Int, _ mat:Surface = .matte,
              power:Float=1, rot:Mat=identity, seg:Int=32, weave:Weave?=nil,
              pigment:((V,V)->(V,Float))?=nil) {
        let dye=rgb(color)
        patch(bone,mat,seg,seg/2,weave:weave) { u,v in
            let a=u*2*Float.pi,b=(v-0.5)*Float.pi
            let q=V(cos(b)*sin(a),sin(b),cos(b)*cos(a))
            let local=V(signedPow(q.x,power),signedPow(q.y,power),signedPow(q.z,power))
            let p=center+rot.direction(local*r)
            let k=2-power
            let n=unit(rot.direction(V(signedPow(q.x,k),signedPow(q.y,k),signedPow(q.z,k))/r))
            let (c,w)=pigment?(p,n) ?? (dye,1)
            return (p,n,c,w)
        }
    }
    func tube(_ bone:Int,_ pts:[V],_ radius:Float,_ color:Int,_ mat:Surface = .thread,
              round:Bool=true, sides:Int=10, taper:((Float)->Float)?=nil) {
        let count=pts.count
        let dye=rgb(color)
        let base=mesh.vertices.count
        var last=V(0,0,1)
        for j in 0..<count {
            let p=pts[j]
            let tangent=unit(pts[min(j+1,count-1)]-pts[max(j-1,0)])
            if abs(simd_dot(tangent,last))>0.985 {last=V(1,0,0)}
            let y=unit(simd_cross(tangent,last))
            let x=unit(simd_cross(y,tangent))
            last=x
            let r=radius*(taper?(Float(j)/Float(count-1)) ?? 1)
            for k in 0...sides {
                let a=Float(k)*2*Float.pi/Float(sides)
                let n=cos(a)*x+sin(a)*y
                mesh.vertices.append(Vertex(p+n*r,n,dye,bone,mat))
                if j>0 && k>0 {
                    let i=base+j*(sides+1)+k
                    mesh.quad(i-sides-2,i-sides-1,i,i-1)
                }
            }
        }
        if round {
            for ix in [0,count-1] {
                let r=radius*(taper?(Float(ix)/Float(count-1)) ?? 1)
                bulb(bone,pts[ix],V(repeating:r),color,mat,seg:12)
            }
        }
    }
    func facePath(_ bone:Int, _ thick:Float,_ tint:Int, _ mat:Surface = .thread,
                  lift:Float=1.28, steps:Int=20, path:(Float)->SIMD2<Float>) {
        let pts=(0...steps).map{ i -> V in
            let q=path(Float(i)/Float(steps))
            return V(q.x,q.y,cloud.front(q.x,q.y)+lift)
        }
        tube(bone,pts,thick,tint,mat)
    }
}
