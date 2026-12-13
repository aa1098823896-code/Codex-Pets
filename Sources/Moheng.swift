import Foundation
import simd

// 墨衡 · hand-carved in model space. +z is the animal's muzzle, +y is up.
// Each decoration shares its mount's transform, including the reverse of the seal.
private enum InkJoint {
    static let torso = 0, head = 1, ear = 2, jaw = 4, tongue = 5
    static let eye = 6, pupil = 8, brow = 10, cheek = 12
    static let tail = 14, plume = 15, tassel = 16, seal = 18, bead = 19
    static let throat = 20, lids = 21, muzzle = 22
    static let upper = 24, elbow = 28, foot = 32
    static let count = 36
}

private enum InkPigment {
    static let base = 0x2C404B, light = 0x3F5660, slate = 0x344C58, mane = 0x20303E
    static let shadow = 0x101C27, hair = 0x293D49, coal = 0x080F1A
    static let vermilion = 0xDA3A26, lacquer = 0x9A201A, garnet = 0x58191B
    static let gold = 0xFFC364, amber = 0xD67D36, copper = 0x9D4A28
    static let jade = 0x3BE3C5, jadeDeep = 0x06615E, cream = 0xFFE3A3
}

// One ring of a loft. Very small terminal rings keep the derivative well defined.
private struct InkR {
    let c: V, a: Float, b: Float, shade: Float
    init(_ h: Float, _ a: Float, _ b: Float, _ z: Float = 0, _ shade: Float = 1, _ x: Float = 0) {
        self.c = V(x,h,z); self.a = a; self.b = b; self.shade = shade
    }
}

private struct InkMount {
    let bone: Int
    let matrix: Mat
    init(_ bone: Int, _ m: Mat = identity) { self.bone = bone; matrix = m }
    func sub(_ m: Mat) -> Self { Self(bone,matrix * m) }
    func on(_ other: Int) -> Self { Self(other,matrix) }
}

private func inkUnit(_ v: V, _ fallback: V = V(0,1,0)) -> V {
    let l = simd_length_squared(v)
    return l < 0.000000001 ? fallback : v / sqrt(l)
}

private func inkPower(_ x: Float, _ e: Float) -> Float {
    if abs(x) < 0.000001 { return 0 }
    return x < 0 ? -pow(-x,e) : pow(x,e)
}

private typealias IP = InkPigment
private typealias IJ = InkJoint
private let inkTau = 2*Float.pi

private final class InkCarver {
    var result = Mesh()
    init() {
        result.vertices.reserveCapacity(55000)
        result.indices.reserveCapacity(290000)
    }

    // The same stitched rings make horns, lacquer curls, limbs and gold settings.
    // Building normals before a reflected mount keeps both halves lit consistently.
    func rings(_ mount: InkMount, _ n: Int, _ rows: Int, _ material: Surface,
               _ sample: (Int,Float) -> (V,V,Float)) {
        let base = result.vertices.count
        var p = [V](), c = [V](), ao = [Float]()
        p.reserveCapacity(rows*n); c.reserveCapacity(rows*n); ao.reserveCapacity(rows*n)
        for j in 0..<rows {
            for i in 0..<n {
                let (v, tint, shade) = sample(j,Float(i)*inkTau/Float(n))
                p.append(v); c.append(tint); ao.append(shade)
            }
        }
        let m = mount.matrix
        let normalMatrix = m.inverse.transpose
        for j in 0..<rows {
            for i in 0..<n {
                let k = j*n + i, k1 = j*n + (i+1)%n
                let du = p[k1] - p[j*n + (i+n-1)%n]
                let dv = p[min(rows-1,j+1)*n+i] - p[max(0,j-1)*n+i]
                let normal = inkUnit(normalMatrix.direction(simd_cross(du,dv)))
                result.vertices.append(Vertex(m.point(p[k]),normal,c[k],mount.bone,material,ao[k]))
                if j+1<rows { result.quad(base+k,base+k1,base+k1+n,base+k+n) }
            }
        }
    }

    func loft(_ mount: InkMount, _ levels: [InkR], _ color: Int, _ finish: Surface = .matte,
              _ n: Int = 16, _ power: Float = 1) {
        let tint = rgb(color)
        rings(mount,n,levels.count,finish) { j,t in
            let r = levels[j]
            let x = r.a * inkPower(sin(t),power), z = r.b * inkPower(cos(t),power)
            return (r.c+V(x,0,z),tint,r.shade)
        }
    }

    func oval(_ mount: InkMount, _ center: V, _ radii: V, _ color: Int, _ finish: Surface = .matte,
              _ n: Int = 14, _ sides: Int = 8, _ ao: Float = 1, _ e: Float = 1) {
        let tint = rgb(color)
        rings(mount,n,sides+1,finish) { j,t in
            let a = (Float(j)/Float(sides)-0.5)*(Float.pi-0.001)
            let r = inkPower(cos(a),e)
            let q = V(inkPower(sin(t),e)*r,inkPower(sin(a),e),inkPower(cos(t),e)*r)
            return (center + radii*q,tint,(0.93+0.07*q.y)*ao)
        }
    }

    // Centred cardinal splines with a parallel-transport frame avoid kinks at cloud tips.
    func stroke(_ mount: InkMount, _ controls: [V], _ radii: [Float],
                _ color: Int, _ finish: Surface = .matte, _ n: Int = 7, _ steps: Int = 2,
                _ flatten: Float = 1, _ ref: V = V(0,0,1), _ dim: Float = 1) {
        precondition(controls.count == radii.count && controls.count > 1)
        let last = controls.count-1, tint = rgb(color)
        var centers = [V](), axes = [V](), normals = [V](), sizes = [Float]()
        let rowCount = steps*last+1
        centers.reserveCapacity(rowCount); sizes.reserveCapacity(rowCount)
        for j in 0...last {
            let next = min(j+1,last)
            let a = controls[max(0,j-1)], b = controls[j]
            let c = controls[next], d = controls[min(j+2,last)]
            let ab = 0.5*(c-a), cd = 0.5*(d-b)
            for k in 0..<(j==last ? 1:steps) {
                let f = Float(k)/Float(steps), f2 = f*f, f3 = f2*f
                let p = b + (c-b)*(3*f2-2*f3)
                let v = p + ab*(f3-2*f2+f) + cd*(f3-f2)
                centers.append(v)
                sizes.append(max(0.006,lerp(radii[j],radii[next],f)))
            }
        }
        var prevB = ref
        for j in 0..<rowCount {
            let tangent = inkUnit(centers[min(rowCount-1,j+1)]-centers[max(0,j-1)])
            let a = inkUnit(simd_cross(tangent,prevB),inkUnit(simd_cross(tangent,V(0,1,0)),V(1,0,0)))
            let b = inkUnit(simd_cross(a,tangent))
            axes.append(a*sizes[j]); normals.append((b*flatten)*sizes[j])
            prevB = b
        }
        rings(mount,n,rowCount,finish) { j,t in
            let p = centers[j] + axes[j]*sin(t) + normals[j]*cos(t)
            let shade = dim * (0.9+0.10*cos(t))
            return (p,tint,shade)
        }
    }

    func line(_ mount: InkMount, _ path: [V], _ r: Float, _ color: Int, _ surface: Surface = .gold,
              _ n: Int = 6, _ steps: Int = 2, _ ref: V = V(0,0,1)) {
        stroke(mount,path,Array(repeating:r,count:path.count),color,surface,n,steps,1,ref)
    }

    // Convex beveled plate facing +z. Shape ranges from a circle to a rounded square.
    func plaque(_ m: InkMount, _ center: V, _ width: Float, _ height: Float, _ depth: Float,
                _ color: Int, _ surface: Surface, _ power: Float = 0.21, _ n: Int = 16) {
        let d = depth, w = width, h = height
        let frame = m.sub(T(center)*RX(Float.pi/2))
        loft(frame,[InkR(-d,0.01,0.01), InkR(-d,w*0.9,h*0.9,0,0.67),
                    InkR(-d*0.48,w,h,0,0.91),InkR(d*0.42,w,h),
                    InkR(d,0.86*w,0.86*h),InkR(d,0.01,0.01)],
             color,surface,n,power)
    }
}

func makeMoheng() -> Mesh {
    let a = InkCarver()
    a.head(); a.mane(); a.torso(); a.legs(); a.cloudTail()
    a.shadeRecesses()
    return a.result
}

private extension InkCarver {
    // Analytic soft occlusion is baked once, in each part's own rest space.
    // Sliding mounts like the pendant cannot leave a shadow stuck on the torso.
    func shadeRecesses() {
        var head = [F4(0,0,0,34),F4(0,10,-10,30),F4(0,31,20,9),F4(0,-10,42,6),
                    F4(1,36,2,9),F4(0,-23,33,10),F4(0,-2,-34,14)]
        for s: Float in [-1,1] {
            head += [F4(15*s,5,36,5),F4(23*s,11,31,5),F4(11*s,-16,35,9),
                     F4(17*s,-5,32,10),F4(34*s,-12,19,10),F4(40*s,0,8,11),
                     F4(30*s,-23,9,12),F4(25*s,-21,22,7),F4(29*s,21,4,12),
                     F4(14*s,29,13,10),F4(39*s,22,0,12),F4(27*s,0,-19,15)]
        }
        let body: [F4] = [F4(0,39,19,33),F4(20,-3,24,15),F4(-20,-3,24,15),
                          F4(20,-3,-24,15),F4(-20,-3,-24,15),F4(0,9,43,8)]
        let tail = [F4(0,18,6,10),F4(0,8,-12,8),F4(0,2,0,6)]
        let feet = [F4(0,8,0,9),F4(0,-4,11,4),F4(-6,-4,10,4),F4(6,-4,10,4)]
        let ribs = [F4(0,16,0,12),F4(0,-18,0,9)]
        let shins = [F4(0,4,0,10),F4(0,-14,0,8)]
        for k in result.vertices.indices {
            let v = result.vertices[k], bone = Int(v.position.w)
            let finish = Int(v.normal.w)
            guard finish == Surface.matte.rawValue || finish == Surface.satin.rawValue else { continue }
            let probes: [F4]
            switch bone {
            case IJ.torso: probes = body
            case IJ.head...IJ.jaw, IJ.brow...IJ.cheek+1, IJ.muzzle...IJ.muzzle+1: probes = head
            case IJ.plume...IJ.tassel+1: probes = tail
            case IJ.upper..<IJ.elbow: probes = ribs
            case IJ.elbow..<IJ.foot: probes = shins
            case IJ.foot..<IJ.count: probes = feet
            default: continue
            }
            let p = v.position.xyz, n = v.normal.xyz
            var depth: Float = 0
            for sphere in probes {
                let d = sphere.xyz-p, r = sphere.w, dd = simd_length_squared(d)
                if dd > 10*r*r { continue }
                let distance = sqrt(dd+0.001)
                let visible = clamp((simd_dot(d,n)+r*0.58)/distance)
                let falloff = min(1,r*r/(dd+0.001))-0.10
                depth += visible*falloff
            }
            result.vertices[k].pigment.w *= 1 - 0.41*depth/(depth+0.71)
        }
    }

    func head() {
        let h = InkMount(IJ.head)
        loft(h,[InkR(-34,0.08,0.08,3,0.54),InkR(-32,15,17,4,0.64),
                InkR(-28,25,25,4,0.75),InkR(-22,32,30,3,0.81),
                InkR(-14,37.5,33,2,0.86),InkR(-5,40.4,35,0,0.91),
                InkR(4,40,34.8),InkR(13,37.7,33),InkR(21,34,29.5),
                InkR(27,29,26,-2),InkR(32.5,22,20,-3,0.93),
                InkR(36,13,12,-3,0.87),InkR(37,0.04,0.04,-3,0.83)],
             IP.base,.matte,32,0.84)
        // Fitted black-lacquer chin. A separate jaw and tongue let a yawn reveal the small canines.
        let jaw = InkMount(IJ.jaw)
        oval(jaw,V(0,-22.9,32.5),V(17.1,8.0,11.5),IP.hair,.matte,20,9)
        oval(jaw,V(0,-20.5,36.1),V(16.5,4.8,8.0),0x200F1B,.matte,16,8)
        oval(InkMount(IJ.tongue),V(0,-21.9,40.6),V(7.6,2.7,4.0),0xD85D58,.matte,14,7)
        for i in 0...1 {
            let s: Float = i==0 ? -1:1
            let side = h.sub(S(V(s,1,1)))
            let m = side.on(IJ.muzzle+i)
            oval(m,V(8.2,-15.8,36.4),V(11.1,7.1,8.1),IP.light,.matte,17,9)
            stroke(m,[V(0.1,-18.5,41.5), V(4,-21.3,41.3),V(11,-22.5,38.2),
                      V(16.2,-20.7,37.8), V(19,-17,35.8)],
                   [0.5,1.1,0.96,0.71,0.05],IP.coal,.matte,6)
            let pores = [V(9,-13.9,44.34),V(13.4,-16,43.4),V(8.0,-17.4,44.2)]
            for p in pores { oval(m,p,V(0.74,0.64,0.38),IP.amber,.gold,6,3,0.91) }
            stroke(m,[V(12.9,-17.8,39.6),V(13.3,-20.3,40.4),V(12.45,-23.8,40.48)],
                   [2.25,1.73,0.06],0xFFF1CB,.satin,8)
            eye(i,side)
            brow(i,side)
            ear(i,side)
        }
        // A heart-shaped nose with two recessed nostrils and a small bridge.
        oval(h,V(0,-8.7,34.7),V(10.2,7.3,5.2),IP.slate,.matte,16,8)
        loft(h,[InkR(-15.9,0.04,0.04,42.5), InkR(-15,2,2.5,43.5),
                InkR(-13,5.3,3.8,43.2), InkR(-10,8.5,4.7,42),
                InkR(-8.2,8.1,4.2,41), InkR(-7.2,5.2,3.0,40.2),
                InkR(-6.9,0.04,0.04,40.2)],0x101B25,.glass,16,0.79)
        for s: Float in [-1,1] {
            let n = h.sub(S(V(s,1,1)))
            oval(n.sub(T(V(4.8,-11.8,45.9))*RZ(0.45)),.zero,V(2.0,1,0.5),IP.coal,.matte,9,5,0.65)
        }
        line(h,[V(0,-14.5,44.4),V(0,-17,42.5),V(0,-20,41.3)],0.66,IP.coal,.matte)
        horn(h)
    }

    func eye(_ i: Int, _ side: InkMount) {
        let mount = side.sub(T(V(17.7,-3.7,31.5)) * RY(0.35) * RZ(0.135))
        let o = mount.on(IJ.eye+i)
        let closed = mount.on(IJ.lids)
        let lid = [V(-10.3,0.4,-0.18),V(-6.9,-1.4,0.84),V(-0.27,-2.75,2.36),
                   V(6.6,-1.8,1.06),V(10.65,0.56,-0.1),V(13.7,3.26,-1.65)]
        stroke(closed.sub(T(V(0,-1.08,0))),lid,[0.04,0.6,0.64,0.59,0.41,0.08],
               IP.amber,.gold,6,3)
        stroke(closed,lid,[0.05,1.23,1.39,1.27,0.93,0.05],IP.coal,.matte,7,3)
        // A deep relievo: dark outer socket, golden lower eyelid and a convex jade iris.
        oval(o,.zero,V(13.4,11.7,4.6),0x091018,.matte,20,9,0.74)
        stroke(o,[V(-11.8,-1,1),V(-9,-7.1,1.3),V(-3,-10.55,1.5),V(5,-10.3,1.2),
                  V(10.2,-6,1),V(12,0.2,0.2)],
               [0.18,0.71,1.07,1.06,0.76,0.15],IP.gold,.gold,7)
        let rr: [Float] = [1,0.95,0.83,0.69,0.42,0.09,0.001]
        let shade: [Float] = [0.35,0.91,1,0.95,0.75,0.68,0.65]
        let low = rgb(0x88FFE0), high = rgb(0x03434C)
        rings(o,26,rr.count,.glass) { j,t in
            let r = rr[j], y = -r*cos(t), x = r*sin(t)
            let p = V(11.1*x-0.1,9.8*y,2.8+4.55*(1-r*r))
            let position = clamp(0.49-0.69*y)
            return (p,(high+(low-high)*position)*shade[j],1)
        }
        let iris = mount.on(IJ.pupil+i)
        oval(iris,V(-0.72,0.7,6.13),V(6.4,7.6,2.42),0x06131D,.glass,20,9,0.94)
        // Highlights stay in the same light field even on the reflected side.
        let sideLight: Float = (i==0 ? 1:-1)
        oval(iris,V(-0.72+sideLight*2.95,4.2,8.31),V(2.14,2.06,0.7),0xFFFFEF,.sparkle,10,5)
        oval(iris,V(-0.72-sideLight*3.6,-2.35,8.05),V(0.95,0.95,0.54),0xBCFFF1,.glow,8,4)
        stroke(o,[V(-7.9,-4.8,4.9),V(-4.7,-7.4,4.59),V(0.2,-8.5,4.2),V(5.1,-7.2,4.1)],
               [0.04,0.42,0.51,0.04],0xB4FFDF,.glow,5)
        stroke(o,[V(-12.3,1,1.35),V(-9.5,6.5,2.3),V(-2.6,9.6,2.4),
                  V(5.9,9.7,2.21),V(11.7,6.5,1.1),V(14.5,9.4,-1.3)],
               [0.22,1.26,1.54,1.57,0.86,0.06],IP.coal,.matte,7)
    }

    func brow(_ i: Int, _ side: InkMount) {
        let m = side.on(IJ.brow+i)
        // Each ruyi brow is a single scroll with two leaf-shaped branches.
        let path = [V(14.3,6.1,37.5),V(12.7,7.7,37),V(10.1,6.8,36.6),
                    V(9.8,4.1,36.6),V(13,2.4,36.2),V(16.7,4.2,35.9),
                    V(17.4,8.1,35.4),V(21.4,10.3,33.5),V(28.2,11.3,29.5),
                    V(34.5,14.6,23.3),V(37.9,20.7,16)]
        let r: [Float] = [0.24,1.35,2.24,2.82,2.63,2.44,2.99,3.63,3.74,2.41,0.06]
        stroke(m.sub(T(V(0,-0.96,-1.16))),path,r.map { $0+0.73 },0x663526,.matte,8,2,0.91)
        stroke(m,path,r,IP.gold,.gold,9,3,0.88)
        stroke(m,[V(14.9,7.7,35),V(16,11.1,34.7),V(13.2,14.2,34.1),V(14.8,18.8,30.2)],
               [2.8,2.2,1.67,0.05],IP.gold,.gold,8)
        stroke(m,[V(22.5,9.9,33.1),V(26,13.8,29.8),V(25.8,17.8,27.3),V(28.4,22.4,23.6)],
               [3.21,2.96,1.55,0.04],IP.gold,.gold,8)
        stroke(m,[V(18.2,8.6,38.1),V(22.1,10.45,36.8),V(27.3,11.9,33),V(33.6,14.6,26.1)],
               [0.05,0.72,0.68,0.08],0xFFE4AA,.gold,5)
    }

    func horn(_ h: InkMount) {
        // Three nested lacquer ridges around the one curved horn.
        loft(h,[InkR(23,12.1,11,17,0.71),InkR(28.4,12,11.7,17.5,0.86),
                InkR(31.4,11.1,11.4,18.5),InkR(33.4,10.2,10.2,19.1),
                InkR(34.1,0.01,0.01,19.1)],IP.amber,.gold,20)
        loft(h,[InkR(31,9.8,10,19.4),InkR(33.4,10.1,10.25,19.5),
                InkR(35,9.3,9.7,20.1),InkR(42.3,7.9,8.4,22,0.78),
                InkR(43.9,8.8,9.1,22.6),InkR(45.1,8.6,9,23),
                InkR(51.5,6.1,6.9,25,0.85),InkR(53.8,6.7,7.2,25.8),
                InkR(55.4,6.4,6.8,26.3),InkR(60.3,4.3,5,27.7),
                InkR(64.6,2.34,2.85,28.5),InkR(67.3,0.65,0.7,28.6),
                InkR(67.8,0.02,0.02,28.7)],IP.vermilion,.enamel,18)
        for (y,r,z) in [(Float(33.7),Float(10.3),Float(19.8)),(43.1,8.73,22.4),(53.3,6.95,25.6)] {
            loft(h,[InkR(y-1,r*0.86,r*0.89,z-0.4,0.88),InkR(y-0.48,r,r*1.05,z-0.2),
                    InkR(y+0.54,r,r*1.05,z+0.2),InkR(y+1,r*0.89,r*0.91,z+0.3)],
                 IP.gold,.gold,18)
        }
        for s: Float in [-1,1] {
            let m = h.sub(S(V(s,1,1)))
            stroke(m,[V(0,17,33),V(4,21.1,31.6),V(8.7,24.2,28.6),
                      V(11.1,28.4,23.8),V(11.3,31.2,19.2)],
                   [0.16,1.39,1.84,1.67,0.09],IP.gold,.gold,7)
            stroke(m,[V(0,22,31.1),V(3,26,29.6),V(5.3,29.7,28.6),V(3.6,33.4,29.25)],
                   [0.07,1.2,1.73,0.12],IP.gold,.gold,7)
        }
        let jewel = h.sub(T(V(0,11.6,34.2))*RX(-0.25)*S(V(0.79,1,1))*RZ(Float.pi/4))
        plaque(jewel,.zero,5.05,5.05,1.44,IP.gold,.gold,0.21,12)
        plaque(jewel,V(0,0,1.45),2.54,2.54,0.91,IP.jadeDeep,.glass,0.26,12)
        oval(jewel,V(-0.27,0.65,2.32),V(1.08,1.42,0.42),IP.jade,.glow,8,4)
    }
}

private extension InkCarver {
    func ear(_ i: Int, _ side: InkMount) {
        let e = side.on(IJ.ear+i).sub(T(V(35.7,17.4,4.3)) * RY(0.33) * RZ(-0.32))
        // Curved shell, concave inner velvet and a single chased rim.
        loft(e,[InkR(-11,0.01,0.01,0,0.5),InkR(-9.5,7,6,-2,0.56,-2),
                InkR(-5,12.6,9,0,0.8,-2),InkR(0.6,13.8,9.4,0,0.86,-1),
                InkR(7,11.6,8.2,0.3,0.94),InkR(13,8.7,6.7,0,1,1.7),
                InkR(20,5.5,4.9,-1,1,3.9),InkR(26,2.9,3,-1.6,1,5.7),
                InkR(31,0.91,1.42,-1,1,6.7),InkR(33,0.03,0.03,0,1,6.95)],
             IP.mane,.matte,16)
        loft(e,[InkR(-6,0.01,0.01,7.4),InkR(-3,6.7,3.9,6,0.65,-1.3),
                InkR(1.4,9.8,4.4,6,0.81,0),InkR(6.1,9.2,4.4,5.3,0.98,0.3),
                InkR(13.1,6.7,3.7,4.3,0.92,2.3),InkR(21,3.1,2.7,2.2,1,4.9),
                InkR(28.7,0.12,0.16,0.9,1,6.34)],0x972E28,.matte,14)
        stroke(e,[V(-8.1,1.8,9.1),V(-8.2,6,8.9),V(-3.1,14.8,7.42),V(1.6,21.7,4.9),
                  V(5.45,28.3,2.6),V(6.85,30.65,1.3),V(8.2,22.9,3.2),
                  V(9.7,14.2,5.65),V(10.5,5.7,7.1),V(7.8,-0.9,8.1)],
               [0.28,1.44,1.53,1.29,0.92,0.64,0.66,0.73,0.79,0.06],IP.gold,.gold,7,3)
        stroke(e,[V(-10.7,0.9,5.8),V(-8.2,-5.1,8.1),V(-1,-6.1,10.1),
                  V(5.5,-1.9,10.2),V(4.2,4.2,10.4),V(0,4.9,11.2),V(-0.4,2.3,11.7)],
               [5.1,4.2,4.05,3.18,2.11,1.6,0.35],IP.hair,.satin,9,3)
        stroke(e,[V(1.45,-2,9.5),V(6.6,5.7,9.31),V(5.79,12,7.75),V(5.88,18.7,5.6),V(6.7,24.55,3.4)],
               [0.14,1.53,1.08,0.68,0.03],IP.garnet,.matte,7,3)
        stroke(e,[V(-6.13,-1.8,-7.6),V(-2,6.51,-7.3),V(4.9,13.6,-6.28),
                  V(6.09,21.2,-5.53),V(6.91,28.33,-3.57)],
               [0.08,1.11,1.17,0.81,0.04],IP.amber,.gold,7,3)
        oval(e,V(5,-5,8.3),V(2.3,2.7,2.4),IP.gold,.gold,9,4)
        oval(e,V(5,-4.7,10.5),V(1.54,1.8,1),IP.jade,.glass,8,5)
    }

    func mane() {
        let h = InkMount(IJ.head)
        // Full back volume keeps the mane continuous in a turn, with overlapping locks
        // swept from the crown instead of billboard tufts.
        oval(h,V(0,0,-13.2),V(42,38,29),IP.shadow,.matte,22,11,0.86)
        for i in 0..<11 {
            let a = Float(i)*inkTau/11
            let r = h.sub(RZ(a))
            let twist: Float = sin(a*3.1)*3.8
            let col = i%2==0 ? IP.mane:IP.hair
            stroke(r,[V(0,3,-27),V(-2.1,13,-33),V(2.1,27,-26),
                      V(5.8,36,-16),V(11.6+twist,40.5,-6),V(17.3+twist,41.1,-3)],
                   [6.9,10.8,12.1,10.8,5.1,0.07],col,.satin,10,3,0.93)
        }
        for i in 0...1 {
            let s: Float = i==0 ? -1:1
            let side = h.sub(S(V(s,1,1)))
            stroke(side,[V(9.4,19.8,22.5),V(12.9,27,17.6),V(17.1,34.9,9.3),
                         V(19,38.6,-1.8),V(16.7,41.8,-9.6),V(11.5,45.5,-14.3)],
                   [2.3,7.1,8.9,7.7,4.9,0.05],IP.hair,.satin,10,3)
            stroke(side,[V(21,17,19.1),V(23.2,25,13.6),V(27.1,30,6.4),
                         V(28,34.9,-3.8),V(24.9,38.3,-11.7)],
                   [0.21,5.35,7.9,4.56,0.13],IP.mane,.matte,9,3)
            let cheek = side.on(IJ.cheek+i)
            // Arcing temple tufts suggest the horns of a traditional guardian lion,
            // while both ear silhouettes remain distinct from the single central horn.
            stroke(cheek,[V(28,9,6),V(37.2,0.6,7.6),V(46.5,-0.8,0.4),
                          V(53.3,5.2,-3.6),V(55.4,12.3,-7.6),V(54.6,16.1,-10.5)],
                   [8.6,11.5,9.6,6.6,3.6,0.05],IP.mane,.matte,11,3)
            stroke(cheek,[V(27,-4,5),V(34.9,-12,6.6),V(43,-15,-1.6),
                          V(51.4,-13.2,-5.1),V(55.1,-6.2,-8.1)],
                   [5.9,10.8,10.3,6.5,0.09],IP.hair,.matte,10,3)
            stroke(cheek,[V(25.6,-11,9),V(27,-22,9),V(33.3,-27.1,4.2),
                          V(41.5,-27.6,0.2),V(49.7,-21.6,-6.2)],
                   [8,10.6,9.1,6.5,0.08],IP.mane,.matte,10,3)
            // Cut two spirals in each cheek. The outer lock wraps onto the side plane.
            let coil = cheek.sub(T(V(34.0,-10.7,18.7))*RY(0.68)*RZ(0.23))
            stroke(coil,[V(-11,15.7,-2),V(-1,13.5,0),V(9.5,9.5,0.7),V(11.8,1.6,1.8),
                         V(8.1,-5.5,2.2),V(0.7,-7,3.7),V(-3.7,-1,4.5),
                         V(-1.9,4,5),V(2.4,4.3,5.4),V(3.6,1.5,5.1),V(2.2,0.3,4.91)],
                   [7.2,8,7.7,6.9,5.29,4.34,3.51,2.96,2.6,1.9,0.28],IP.slate,.satin,12,4)
            stroke(coil,[V(-6,8.55,6.1),V(1.6,9.41,7.76),V(7.98,7.77,8.45),
                         V(11.72,3.1,8.77),V(11.62,-0.3,8.21)],
                   [0.06,0.52,0.79,0.51,0.04],IP.light,.satin,6,3)
            stroke(cheek,[V(11.2,-29,15.3),V(18.9,-30.4,19.7),V(27.2,-26.6,21.1),
                          V(29.9,-20.1,22.6),V(27.5,-15.2,24),V(23.6,-15.2,25.4),V(22.6,-19,25.1)],
                   [5.6,7,7.65,6.29,4.7,2.5,0.04],IP.hair,.satin,9,3)
            stroke(cheek,[V(39.7,-1.8,17.2),V(44.3,-0.1,15.7),V(48.1,3.7,11),
                          V(51.5,9.6,4.1)],[0.07,0.99,1.1,0.06],IP.amber,.gold,6,2)
        }
        // The hair whorl is also sculpted on the reverse, visible as he spins.
        let back = h.sub(T(V(0,0,-39.7))*RY(Float.pi))
        stroke(back,[V(-1,20,-4.3),V(10.4,14,-0.1),V(13,3,0.5),V(9.7,-8.4,1.6),
                     V(1.1,-12.4,2.4), V(-9.5,-8.8,3.4),V(-11.7,1.7,4.2),
                     V(-6.72,8.42,5.2),V(1.76,8.72,5.3),V(6.4,3,6.1),
                     V(3.84,-3.22,7.1),V(-1.72,-3.6,7.1),V(-3.51,0.4,8.21),V(0.7,2.1,8.21)],
               [3.6,5.9,6.8,7.2,6.44,5.94,5.46,5.67,5.13,4.11,3.54,3.2,2.28,0.09],
               IP.hair,.satin,9,3)
        stroke(back,[V(-13,-7,7.7),V(-10.7,-11,8.34),V(-4.3,-14.4,8.73),
                     V(4.12,-15.1,7.77),V(11.55,-9.9,7.93),V(15.2,-1.6,7.34)],
               [0.08,0.53,0.81,0.91,0.72,0.08],IP.amber,.gold,6,3)
        // A single asymmetric wind-combed lock in front of the rear crest.
        stroke(h,[V(1.4,30.2,10),V(-3.1,36.4,4.4),V(0.9,41.1,-3),V(8.8,44.7,-9.9),
                  V(11.3,48.1,-14.4),V(10.4,50.9,-17.7)],
               [5.68,8.2,7.95,6.2,3.2,0.11],IP.slate,.matte,10,3)
    }
}

private extension InkCarver {
    func torso() {
        let body = InkMount(IJ.torso)
        loft(body,[InkR(-24,0.05,0.05,2,0.48),InkR(-22,16.3,29,0,0.53),
                   InkR(-17.8,23,36,0,0.74),InkR(-10.2,27.6,40.7,0,0.76),
                   InkR(-2,28.3,42,0,0.85),InkR(7.6,27.2,42.5,1.3,0.91),
                   InkR(14.7,24.1,39,2,0.97),InkR(20.3,19.7,31.5,4,0.94),
                   InkR(23.5,9,19.5,7,0.81),InkR(24.5,0.05,0.05,7,0.81)],
             IP.base,.matte,24,0.85)
        oval(InkMount(IJ.throat),.zero,V(25.8,22,23.5),IP.mane,.matte,17,8,0.89)
        oval(body,V(0,1.6,26.7),V(24.6,24.3,19.6),IP.mane,.matte,17,9,0.88)
        // A collar of overlapping dark lacquer scales. The chain rests on the chest.
        for s: Float in [-1,1] {
            let b = body.sub(S(V(s,1,1)))
            stroke(b,[V(3,7.2,46.9),V(12.3,11.8,44.3),V(21.9,15.2,37.7),
                      V(24.7,18.1,26.1),V(23.1,21.2,10.3),V(14.7,24.2,0),V(0,23.7,-2)],
                   [2.2,2.73,2.9,2.8,2.69,2.42,2.1],IP.copper,.gold,8)
            stroke(b,[V(2.8,7.9,48.2),V(12.5,12.5,45.6),V(22.5,16.2,38.8),
                      V(26.5,18.8,26.1),V(24.1,22.4,10.5),V(14.7,25.5,-0.3),V(0,24.7,-3.1)],
                   [1.7,1.85,1.77,1.84,1.7,1.77,1.7],IP.gold,.gold,7)
            for j in 0..<4 {
                let z = Float(j)*(-9)+6
                let q = b.sub(T(V(12,18.8-0.075*abs(z),z))*RY(0.4))
                stroke(q,[V(-5,2.3,8.9),V(-1.1,4.9,2.1),V(2.9,3.8,-3),
                          V(7.3,1.8,-6.8),V(11.3,1.2,-9.2)],
                       [2.7,5.7,5.11,3.3,0.08],j%2==0 ? IP.mane : IP.hair,.matte,8,2,0.92)
            }
            stroke(b,[V(19.3,-13,15.1),V(26.3,-10.7,10.1),V(28.8,-9.4,-1.2),
                      V(27.8,-7.1,-11.4),V(23.2,-0.5,-17.5)],
                   [4.2,4.76,3.6,2.64,0.32],IP.mane,.matte,8)
            stroke(b,[V(27,-5.3,12.2),V(29.4,-4.6,7),V(28.9,-1.5,2.1),
                      V(29.1,0.2,-3.1),V(29.3,-2,-7.2),V(29.6,-1,-11.6)],
                   [0.08,1.3,1.18,1.2,1.02,0.09],IP.amber,.gold,6,3,1,V(1,0,0))
        }
        seal()
    }

    func seal() {
        // The double square seal is real relief on both faces. Four small jade studs,
        // a swivel bail, and a drop bead let it swing independently under the chin.
        let m = InkMount(IJ.seal)
        plaque(m,V(0,-15,0),13.85,13.85,3.35,IP.copper,.gold,0.16,24)
        plaque(m,V(0,-15,0.81),13.29,13.29,3.39,IP.gold,.gold,0.17,24)
        for s: Float in [-1,1] {
            let f = m.sub(T(V(0,-15,0.42))*S(V(1,1,s)))
            plaque(f,V(0,0,3.5),11.33,11.33,0.58,0x632D1A,.matte,0.14,20)
            plaque(f,V(0,0,4.11),10.2,10.2,0.69,IP.gold,.gold,0.16,20)
            plaque(f,V(0,0,4.72),7.57,7.57,0.54,IP.copper,.gold,0.17,20)
            plaque(f,V(0,0,5.27),6.27,6.27,0.57,IP.amber,.gold,0.17,16)
            // A square meander with two relief rails crossing the inset field.
            for t: Float in [-1,1] {
                let corner = f.sub(S(V(t,t,1)))
                line(corner,[V(-4.65,3.7,6.11),V(2.8,3.7,6.11),V(3.9,3.15,6.11),
                             V(3.9,0,6.11),V(3.9,-0.9,6.11)],
                     0.87,IP.cream,.gold,6,1)
                for y: Float in [-1,1] {
                    oval(corner,V(11.47,y*11.47,3.75),V(1.04,1.04,1.05),IP.cream,.gold,7,4)
                }
            }
            plaque(f.sub(T(V(0,0,6.05))*RZ(Float.pi/4)),.zero,1.78,1.78,0.66,IP.jade,.glow,0.37,8)
        }
        var bail = [V]()
        for k in 0...14 {
            let a = Float(k)*inkTau/14
            bail.append(V(sin(a)*3.9,cos(a)*4.5,0))
        }
        line(m,bail,1.7,IP.gold,.gold,7,1)
        oval(m,V(0,-2,0.33),V(3.3,2.6,3.88),IP.gold,.gold,11,5)
        let bead = InkMount(IJ.bead)
        oval(bead,V(0,-1.7,0),V(2.7,2.64,2.45),IP.amber,.gold,9,5)
        oval(bead,V(0,-4.35,0),V(2.71,3.1,2.56),0x12A996,.glass,10,5)
        oval(bead,V(0,-6.9,0),V(1.58,1.51,1.5),IP.gold,.gold,7,4)
    }

    func legs() {
        for leg in 0..<4 {
            let front = leg<2, sign: Float = leg%2==0 ? -1:1
            let mirror = S(V(sign,1,1))
            let a = InkMount(IJ.upper+leg,mirror), e = InkMount(IJ.elbow+leg,mirror)
            // Upper and lower links overlap past the joint centers, so no gap opens
            // when bending the elbow. Compression affects the link, never the paw.
            loft(a,[InkR(-27,0.01,0.01,0,0.6),InkR(-25,6.1,7.9,0,0.7),
                    InkR(-20.6,10.3,10.4,0,0.8),InkR(-13.1,12.1,13.3,0,0.89),
                    InkR(-5.2,13.35,14.3,0,0.99),InkR(2.3,13,13.5),
                    InkR(9.3,10.6,10.7), InkR(13.5,7.2,6.9),InkR(15.4,0.04,0.04)],
                 front ? IP.base:IP.hair,.matte,17,0.92)
            loft(e,[InkR(-21.2,0.03,0.03,0,0.67),InkR(-17.1,7.14,7.76,0,0.77),
                    InkR(-10.1,8.2,8.21,0,0.9),InkR(-3.5,9.48,9.71),
                    InkR(1.3,9.58,9.6,0,0.91),InkR(4.5,7.6,7.26,0,0.72),
                    InkR(6.7,0.04,0.04,0,0.63)],IP.hair,.matte,14)
            stroke(e,[V(1.3,-9.1,-3),V(3.17,-6.1,-9.1),V(2.83,-0.5,-12.5),
                      V(2.19,5.3,-14.7)],
                   [4,4.1,2.71,0.04],IP.mane,.matte,7)
            // Heraldic scroll on the outside-front quadrant of each shoulder.
            let emblem = a.sub(RY(front ? 0.91:1.32))
            let vine = [V(-1.9,-4.3,14.8),V(1,-2.4,14.8),V(3.2,-3.7,14.44),
                        V(3.9,-7,14.19),V(1,-9.1,14.5),V(-3.1,-8.6,14.1),
                        V(-6.8,-5.2,12.9),V(-6.69,-0.05,12.9),V(-2.73,4.7,13),
                        V(3.2,7.9,11.1),V(5.64,12.5,7.3),V(5.7,15.5,1.1)]
            let radii: [Float] = [0.24,1.04,1.38,1.55,1.7,1.95,1.93,1.9,1.76,1.47,1.09,0.07]
            stroke(emblem.sub(T(V(0,-0.37,-0.69))),vine,radii.map { $0+0.72 },IP.copper,.matte)
            stroke(emblem,vine,radii,front ? IP.gold:IP.amber,.gold,7)
            stroke(emblem,[V(-4.9,-7.4,13.9),V(-0.66,-11,13.7),V(1.27,-14.35,13.21),V(0.6,-18.9,11.5)],
                   [1.78,1.6,1.35,0.08],IP.amber,.gold,6)
            // Low segmented cuff with a wave and a raised silk knot.
            loft(e,[InkR(-17.9,7.5,7.5,0,0.65),InkR(-16,9.5,9.7),
                    InkR(-14.7,9.6,9.8),InkR(-13.8,8.36,8.41),
                    InkR(-10,8.7,8.68),InkR(-9.1,9.6,9.4),InkR(-7.6,8.8,8.9)],
                 IP.amber,.gold,15)
            loft(e,[InkR(-14.5,9.3,9.41),InkR(-12.3,9.2,9.28),
                    InkR(-10.5,9.7,9.61),InkR(-9.55,9.51,9.68)],IP.garnet,.matte,14)
            oval(e,V(0,-11.9,9.4),V(3.15,3.6,1.68),IP.gold,.gold,9,5)
            oval(e,V(0,-11.8,10.6),V(1.56,2.16,1.05),IP.jadeDeep,.glass,8,4)
            foot(InkMount(IJ.foot+leg,mirror))
        }
    }

    func foot(_ m: InkMount) {
        // Three articulated-looking toe caps and a padded sole which becomes
        // visible when the paw waves. The reference plane is 8.5 units below the ankle.
        loft(m,[InkR(-8.49,0.05,0.05,2.65,0.5),InkR(-8.3,8.7,10.6,2.3,0.7),
                InkR(-6.3,10.2,12.3,2.7,0.8),InkR(-2,10.57,12.8,2.26,0.99),
                InkR(2,9.7,10.6,0.5),InkR(5.1,7.5,7,0.07), InkR(6.1,0.04,0.04)],
             IP.mane,.matte,14,0.78)
        oval(m,V(0,-8.14,0.11),V(6.51,0.41,5.4),0x9C5550,.matte,10,4)
        for i: Float in [-1,0,1] {
            let z: Float = 11.74-abs(i)*1.6
            let toe = m.sub(T(V(i*6.53,0,z))*RY(i*0.23))
            oval(toe,V(0,-3.65,0),V(4.41,4.82,5.72),IP.slate,.matte,10,6)
            stroke(toe,[V(0,-3.27,2.49),V(0,-3.3,4.94),V(0,-4.5,6.4),V(0,-7.71,7.72)],
                   [1.51,2.03,1.54,0.19],IP.gold,.gold,7,2,1,V(0,1,0))
            oval(toe,V(0,-8.07,-0.41),V(2.45,0.44,2.73),0xB77361,.matte,7,4)
        }
    }
}

private extension InkCarver {
    func cloudTail() {
        let root = InkMount(IJ.tail)
        stroke(root,[V(0,1,3),V(0,-2.2,-7),V(0,-6.6,-15),V(0,-5.1,-21),
                     V(0,0,-25.7),V(0,7,-27)],
               [8.3,7.47,6.31,5.51,5.53,5.3],IP.mane,.matte,11,3,1,V(1,0,0))
        let band = root.sub(T(V(0,0,-25.5))*RX(-0.49))
        loft(band,[InkR(-3.22,5.7,5.74),InkR(-2.48,6.7,6.7),
                   InkR(-1.06,6.86,6.88),InkR(0,6.3,6.3),InkR(2.11,7.5,7.5),
                   InkR(3.46,7.3,7.6)],IP.amber,.gold,13)
        let p = InkMount(IJ.plume)
        // The rising tail opens into three flame shapes. Both sides are decorated
        // because the pupil follows the cursor across left and right profiles.
        stroke(p,[V(0,-3.2,1),V(0,3.68,1.21),V(0,10,4),V(0,20.1,5.61),
                  V(0,27.61,3.85),V(0,34.1,2.05),V(0,40.2,3.22)],
               [3.63,7.1,10.65,11.33,7.92,3.95,0.09],IP.hair,.satin,12,3,0.9,V(1,0,0))
        stroke(p,[V(0,0,0),V(0,2.3,-7.8),V(0,9.2,-13.56),
                  V(0,16.7,-14.12),V(0,22.3,-12.83),V(0,27.15,-14.12)],
               [4.61,7.1,7.26,6.39,3.42,0.15],IP.mane,.matte,9,3,1,V(1,0,0))
        for i in 0...1 {
            let s: Float = i==0 ? -1:1
            let f = p.sub(S(V(s,1,1)))
            stroke(f,[V(10.47,14.5,2.34),V(11.01,18.1,3.15),V(10.72,19.39,6.5),
                      V(10.34,16.68,9.45),V(9.68,11.89,8.53),V(7.61,8.34,3.34),
                      V(7.93,10.72,-1.1),V(8.72,17.6,-2.91),V(7.66,24.83,-1.47),
                      V(5.89,29.91,1.81),V(2.97,34,2.92),V(0.47,39.43,3.1)],
                   [0.11,1.22,1.32,1.56,1.72,1.61,1.35,1.53,1.13,1.03,0.74,0.07],
                   IP.gold,.gold,7,3,1,V(1,0,0))
            let q = f.on(IJ.tassel+i)
            stroke(q,[V(2,1,-2.1),V(8.8,1.5,-5.1),V(11.2,7.91,-8.6),
                      V(10.4,14.7,-8.52),V(12.8,19.6,-6.1)],
                   [3.2,5.65,6.1,3.72,0.11],IP.hair,.matte,9,3)
            stroke(q,[V(10.3,-0.6,-3.13),V(15.71,4.61,-7.58),V(16.6,8.3,-9.3),
                      V(13.5,14.9,-9.3),V(12.4,18,-6.8)],
                   [0.06,1.27,0.92,0.59,0.11],IP.amber,.gold,6,2)
        }
    }
}

// The rest geometry of each leg link extends down its local -Y axis. The pole
// controls the bend plane, while the ankle remains foot-locked in view space.
private func inkLink(_ a: V, _ b: V, _ span: Float, _ yaw: Mat) -> Mat {
    let v = yaw.transpose.direction(b-a)
    let length = max(0.001,simd_length(v))
    let axis = v/length
    let q = simd_quatf(from:V(0,-1,0),to:axis)
    let scale = S(V(1,max(0.43,length/span),1))
    return T(a)*yaw*Mat(q)*scale
}

func poseMoheng(_ p: Pose) -> [Mat] {
    var b = Array(repeating:identity,count:IJ.count)
    let t = p.time, gaze = V(clamp(p.lookX,-1,1),clamp(p.lookY,-1,1),0)
    let run = clamp(abs(p.run)), air = clamp(p.airborne), motion = sin(p.stride)
    let sleep = clamp(p.sleep), sit = clamp(p.sit)*(1-sleep), reach = clamp(p.hug)
    let crouch = clamp(p.crouch)*(1-sleep)
    // During breathing the shared hand tracks only flex the shoulders.
    // Keep a quadruped's front paws on the ground until a deliberate lift.
    let left = clamp(p.left)*smooth(0.076,0.17,p.left)
    let right = clamp(p.right)*smooth(0.076,0.17,p.right)
    let arms = max(reach,max(left,right))
    let chestLift = clamp(min(left,right)*1.3+reach)
    let consecrate = smooth(0.53,0.94,p.power)*smooth(0.59,0.85,reach)
    let stand = (1-sleep)*(1-run)
    let beat = sin(t*2.78), happy = max(0,p.smile)
    let bob = run*(3.2*motion*motion-0.9)
    let shoulderY = 43.5 + bob + p.breath*1.2 + p.stretch*4.6
    let drop = 9.4*crouch + 10.6*sit + 17.1*sleep
    let y = shoulderY-drop+chestLift*3.4
    let turn = -0.786*(1-0.84*arms)*(1-run) + p.run*1.145
    let heading = RY(turn)
    let chestPitch = -0.265*sit-0.108*chestLift + run*0.042*cos(2*p.stride) + sleep*0.055
    let trunk = T(V(-p.lean*19,y,0))*RZ(p.lean*0.76)*heading*RX(chestPitch)
    b[IJ.torso] = trunk*S(V(1+p.breath*0.013,1+p.breath*0.028,1))
    var anchor = trunk.point(V(0,0,24))
    anchor.x += gaze.x*6.8 - p.lean*25
    anchor.z += 5.3 + 12.5*sleep + 5.7*crouch
    anchor.y += 52.3 + 1.35*p.breath + 4.63*gaze.y + 3.2*p.stretch
    anchor.y -= 6.7*crouch + 27*sleep + 4.1*arms
    anchor.y -= 3.4*air
    let follow = (1-run)*(1-sleep)
    // Neutral eyes are level and face the viewer even in the quarter-turned stance.
    let aim = gaze.x*(0.94*follow) + p.run*1.104 - 0.174*sleep
    let pitch = p.nod*0.79-gaze.y*0.534*follow+0.104*sleep+run*0.051*cos(p.stride*2)
    let roll = p.tilt + p.lean*0.45 + 0.072*sleep
    let head = T(anchor)*RZ(roll)*RY(aim)*RX(pitch)
    b[IJ.head] = head
    let throatPoint = (anchor + trunk.point(V(0,6,23)))*0.5
    b[IJ.throat] = T(throatPoint)*heading
    let open = max(0,min(1.25,p.mouth))
    let jawShift = V(0,1.95-open*4.7+happy*0.49,-0.5+open*0.71)
    b[IJ.jaw] = head*T(jawShift)*pivot(V(0,-17,24),RX(open*0.19))
    b[IJ.tongue] = b[IJ.jaw]*T(V(0,0.93+open*1.84,-4.7+open*5.91))
    let eyeClosure = max(clamp(p.blink),sleep)
    let sealEye = smooth(0.74,0.978,eyeClosure)
    b[IJ.lids] = head*T(V(0,0,0.89-8.7*(1-sealEye)))
    for i in 0...1 {
        let s: Float = i==0 ? -1:1
        let earFlick = 0.036*sin(t*3.4+2.2*s)+0.12*p.wiggle+0.096*run*motion
        let angle = s*(0.023+earFlick-0.52*sleep-0.29*crouch+0.11*air)-0.14*p.tilt
        let ear = RZ(angle)*RX(-0.35*run-0.3*sleep+0.08*sin(t*2.2+s))
        b[IJ.ear+i] = head*pivot(V(s*35.7,17.4,4.3),ear)
        let cheekAngle = p.lean*0.25+p.wiggle*0.031+0.041*s*air+motion*run*0.041
        b[IJ.cheek+i] = head*pivot(V(33*s,7,12),RZ(cheekAngle))
        let axis = T(V(s*17.7,-3.7,31.5))*RY(s*0.35)*RZ(s*0.135)
        let squash = V(1.0-0.044*eyeClosure,max(0.068,1-eyeClosure*0.954),1.0-eyeClosure*0.27)
        let lid = T(V(0,-eyeClosure*1.27,-7.3*sealEye))*S(squash)
        let socket = head*axis*lid
        let move = V(gaze.x*2.46*stand+1.17*p.run,1.86*gaze.y*stand-0.67*p.nod,-1.9*sealEye)
        let pupil = T(move)*S(V(1+0.044*p.blush,1,1))
        let eyeBack = axis.inverse
        b[IJ.eye+i] = socket*eyeBack
        b[IJ.pupil+i] = socket*pupil*eyeBack
        let browUp = -0.6+0.8*open+2.08*happy-1.5*crouch+gaze.y*1.21-eyeClosure*2.6
        let expression = -0.144*happy+0.086*p.smile - 0.136*max(0,-p.smile)
        let brow = T(V(0,browUp,2.18))*pivot(V(23*s,10,31),RZ(s*expression))
        b[IJ.brow+i] = head*brow
        b[IJ.muzzle+i] = head*T(V(-0.45*s,0.11,0.47))*pivot(V(1*s,-16,36),RZ(p.smile*s*0.164))
    }

    let hung = trunk.point(V(0,8.16,49))
    let swing = 0.051*beat+0.16*run*motion+0.116*p.wiggle + (p.left-p.right)*0.065
    // Keep the drop clear of the floor. At rest the pendant hangs vertically,
    // then folds onto the forepaws as the chest lowers into sleep.
    let sealPitch = max(0.064+air*0.39+run*0.114,acos(clamp((hung.y-1.9)/37.8)))
    let seal = T(hung)*RY(turn*0.60)*RZ(swing)*RX(-sealPitch)
    b[IJ.seal] = seal
    b[IJ.bead] = seal*T(V(0,-28.6,0))*RZ(0.17*sin(t*2.78-0.42)+0.4*run*motion)
    let wag = 0.136*sin(2.48*t)+0.22*p.wiggle+run*motion*0.12
    let tailAngle = 0.032+0.082*beat+0.21*happy-air*0.22-sleep*0.57 - 0.23*run
    let tail = trunk*T(V(0,5.51,-34.6))*RY(wag)*RX(tailAngle)
    let plume = tail*T(V(0,6.3,-27))*RX(0.093*sin(t*2.8-0.79)-0.32*run-0.25*sleep)
    b[IJ.tail] = tail; b[IJ.plume] = plume*RZ(wag*0.73)
    for i in 0...1 {
        let lag = 0.113*sin(t*2.73-Float(i)*0.8)+0.43*wag
        b[IJ.tassel+i] = b[IJ.plume]*RZ(lag)
    }

    for leg in 0..<4 {
        let front = leg<2
        let s: Float = leg%2==0 ? -1:1
        let d: Float = front ? 1:-1
        let phase = p.stride + (s*d<0 ? .pi:0) + (front ? 0:0.48)
        let step = sin(phase)*run, up = max(0,cos(phase))*run
        let sideArm = s<0 ? left:right
        let lift = front ? lerp(sideArm,0.338+0.49*sideArm,reach):0
        let poke = smooth(0,0.91,lift)
        let baseZ: Float = front ? 24:-23
        let shoulder = trunk.point(V(s*19.17,front ? 1.29:0,baseZ))
        let width = 21.45 + 4.7*crouch + 5.32*sleep + 3.1*air
        var ankle = V(s*width,8.5 + 10.42*up,baseZ*1.14 + step*17.1)
        ankle.y += 8.41*air
        ankle.z += d*(3.1*crouch+11.17*sleep+7.64*air)
        if front {
            let spread = 8.1*p.open+4.6*p.wave
            let maxX = 47.1 + spread
            let waveX = lerp(width,maxX,poke)
            ankle.x = s*lerp(waveX,10.1,reach)
            ankle.y += (64.8+6*p.wave)*lift + 6.2*p.open
            ankle.z += 27*smooth(0,0.66,lift) + 7*reach + 6.11*p.open
            ankle.z += 13.6*reach*(1-smooth(0.34,0.66,lift))
            ankle.z += 4.1*sit
            // The paw pads frame, rather than occlude, the central seal as it lights up.
            let hold = V(26.8*s,hung.y-15.7,51.6)
            ankle += (hold-ankle)*consecrate
        } else {
            ankle.z += 13.7*sit
            ankle.x += s*5.1*sit
        }
        let paw = heading.point(ankle)
        let delta = (paw-shoulder)
        let len = simd_length(delta)
        let axis = inkUnit(delta)
        let pole = heading.direction(V(0.22*s+0.71*poke*s, -0.34 - 0.96*poke, -d*(1-0.6*poke)))
        let bend = inkUnit(pole-axis*simd_dot(pole,axis))
        let flex = sqrt(max(0,19.72*19.72-0.25*len*len))
        let arclength = max(4.1,min(17.8,flex)) + 1.9*up
        var knee = shoulder+delta*0.54+bend*arclength
        knee.y = max(knee.y,14.9)
        b[IJ.upper+leg] = inkLink(shoulder,knee,20,heading)
        let lower = inkLink(knee,paw,16.5,heading)
        // The elbow tuft is compliant. As a shin flattens against the floor the
        // fur and cuff compress across their section, preserving the planted foot.
        let vertical = lower.columns.1.y
        let radial = sqrt(max(0.0001,lower.columns.0.y*lower.columns.0.y+lower.columns.2.y*lower.columns.2.y))
        let cuff = (knee.y-16*vertical-0.24)/(9.8*radial)
        let tip = (knee.y+5.3*vertical-0.18)/(14.8*radial)
        let widthScale = clamp(min(cuff,tip),0.62,1)
        b[IJ.elbow+leg] = lower*S(V(widthScale,1,widthScale))
        let raise = -1.49*poke+(front ? reach*0.26:0)+air*(front ? -0.57:0.30)
        let torsion = front ? s*(0.27*lift+0.53*poke*p.wave+0.23*reach) : 0
        let pawPitch = raise + 0.48*step*up
        b[IJ.foot+leg] = T(paw)*heading*RZ(torsion)*RY(s*(0.065-(front ? 0.54*consecrate:0)))*RX(pawPitch)
    }
    return b
}
