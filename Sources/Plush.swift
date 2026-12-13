import Foundation
import simd

private let leftEye=V(-15.6,-3,40.9)
private let rightEye=V(15,-3,40)

extension PlushBuilder {
    func shapeHead() {
        var style=coat;style.head=true
        patch(1,.velvet,144,80,weave:style) { u,v in
            let theta=u*2*Float.pi,phi=(v-0.5)*Float.pi
            let p=cloud.along(V(cos(phi)*sin(theta),sin(phi),cos(phi)*cos(theta)))
            let n=cloud.normal(p)
            var c=V(repeating:1.0)
            var ao:Float=1
            let front=smooth(0,24,p.z)
            let x=abs(p.x),y=p.y
            if blue {
                let d=smooth(-52,54,y-0.17*p.x)
                let bottom=blend(rgb(0x3445ec),rgb(0x477ffa),smooth(0,0.62,d))
                c=blend(bottom,rgb(0x8b91ff),smooth(0.58,1,d))
                let cheek=gaussian(x-46,y+13,10,8)*front
                c=blend(c,rgb(0xf798cc),0.91*cheek)
                let inset=powf(x/44,3.15)+powf(abs(y+3)/27,3.15)
                ao-=0.37*front*(1-smooth(0.95,1.51,inset))
            } else {
                let face=gaussian(p.x,y+7,49,33)*front
                c=blend(rgb(0xfff6ec),rgb(0xffc9db),face*0.96)
                c=blend(c,rgb(0xff95ba),gaussian(x-30,y+14,13,9)*0.65*front)
                c=blend(c,rgb(0xffcfdf),0.40*gaussian(x-28,y+7,22,38))
                c=blend(c,rgb(0xfffdf9),smooth(15,45,y)*0.53)
                ao-=front*0.24*gaussian(p.x+15.6,y+3,9.0,8.6)
                ao-=front*0.11*gaussian(p.x-15,y+2,8.3,5.2)
            }
            ao-=0.058*smooth(0,-34,y)*(1-smooth(18,38,x))
            return (p,n,c,ao)
        }
    }
    func dressBody() {
        let cream=rgb(0xfffaf4), peach=rgb(0xffc8db)
        let azure=rgb(0x4267e9),cobalt=rgb(0x354be3)
        let icy=rgb(0x85c8ff)
        var bodyCoat=coat
        bodyCoat.length*=0.9
        bulb(0,V(0,0,0),V(28.3,26.6,24.5),0,.velvet,power:0.9,seg:56,weave:bodyCoat){ p,n in
            let belly=gaussian(p.x,p.y+6,20,18)*smooth(0.25,0.85,n.z)
            let c=self.blue ? blend(blend(cobalt,azure,smooth(-20,13,p.y)),icy,0.42*belly)
                            : blend(peach,cream,0.17+0.4*belly)
            let center=0.12*smooth(8,27,p.y)
            let arms=0.11*smooth(19,29,abs(p.x))*smooth(-17,3,p.y)
            return (c,1-center-arms)
        }
        for i in 0..<2 {
            let s:Float=i==0 ? -1 : 1
            bulb(2+i,V(0,-14.7,0),V(10.9,20.6,12),0,.velvet,power:0.94,seg:36,weave:bodyCoat) {p,n in
                let t=smooth(-3,-30,p.y)
                let color=self.blue ? blend(cobalt,rgb(0x468df3),t) : blend(peach,cream,t)
                let under=0.13*smooth(-21,4,p.y)+0.08*max(0,-s*n.x)
                return (color,1-under)
            }
            bulb(4+i,V(0,-6,0),V(11.6,14,12),0,.velvet,power:0.85,seg:32,weave:bodyCoat) { p,n in
                let c=self.blue ? blend(cobalt,azure,0.35) : blend(peach,cream,0.22)
                return (c,1-0.14*smooth(-13,3,p.y)-0.08*max(0,-s*n.x))
            }
            var sock=bodyCoat
            sock.length*=0.73
            bulb(6+i,V(0,0,2.5),V(13.4,8.4,15.5),0,.velvet,power:0.70,seg:32,weave:sock) { p,n in
                let toe=smooth(-2,14,p.z)
                let c=self.blue ? blend(rgb(0x304ada),rgb(0x588fff),toe) : blend(rgb(0xffe5e6),cream,toe)
                return (c,1-0.16*smooth(-2,-8,p.y))
            }
        }
    }
    func peachFace() {
        let cocoa=0x361b20
        // The asymmetry is intrinsic to the face even through a full turn.
        let eyeZ=cloud.front(leftEye.x,leftEye.y)
        let eye=V(leftEye.x,leftEye.y,eyeZ+0.72)
        let normal=cloud.normal(eye)
        let rotation=RY(atan2(normal.x,normal.z))*RX(-asin(normal.y))
        bulb(8,eye,V(7.51,7.68,3.64),0x32161c,.glass,rot:rotation,seg:48) {p,n in
            let light=smooth(-2,-7,p.y-eye.y)
            return (blend(rgb(0x30151a),rgb(0x843e32),light*0.82),1)
        }
        for (x,y,r) in [(Float(2.28),Float(2.69),Float(2.17)),(-2.8,-3.6,0.80)] {
            let z=3.6*sqrtf(1-x*x/56-y*y/58)+0.17
            bulb(8,eye+rotation.direction(V(x,y,z)),V(r,r,0.69*r),0xfffcf9,.sparkle,rot:rotation,seg:20)
        }
        facePath(18,1.02,cocoa) { t in
            SIMD2<Float>(leftEye.x+(t-0.5)*12,leftEye.y+1.9*sin(Float.pi*t))
        }
        facePath(9,1.08,cocoa){t in
            let x=t*10.2
            return SIMD2<Float>(9.7+x, -2.9+5.3*t+0.35*sin(t*Float.pi))
        }
        facePath(9,1.13,cocoa){t in
            SIMD2<Float>(9.7+t*10.9, -2.9-4.4*t-0.77*sin(t*Float.pi))
        }
        for j in 0..<2 {
            let dir:Float=j==0 ? -1 : 1
            facePath(10+j,0.98,cocoa,lift:1.58) { t in
                SIMD2<Float>(14.64*dir+6.2*(t-0.5),11.6+0.25*sin(t*Float.pi))
            }
            // A single run of peach thread embroidered into the cheek.
            let start=V(dir*29,-17.7,0)
            var points=[V]()
            let knots:[SIMD2<Float>]=[[-6,3.1],[-5.5,-2.4],[-4.8,-3.3],[-3.6,-2.2],[-1.4,1.65],[-0.6,1.95],[0,-0.5],[0.7,-1.3],[1.35,-1.0],[3.1,1.65],[3.6,1.65],[4.6,-0.83],[5.3,-0.97],[6.5,0.05]]
            for k in knots {
                let x=start.x+k.x,y=start.y+k.y
                points.append(V(x,y,cloud.front(x,y)+1.38))
            }
            tube(15+j,points,0.44,0xfe8eae,.thread)
        }
        facePath(12,0.98,cocoa,lift:1.37){ t in
            let a=(t-0.5)*Float.pi
            return SIMD2<Float>(7.47*sin(a),-9.0-5.2*cos(a))
        }
        let z=cloud.front(0,-12)
        bulb(13,V(0,-11.9,z+0.8),V(6.7,5.2,1.41),0x532333,.matte,rot:RX(0.20),seg:28)
        bulb(13,V(0,-14.1,z+1.75),V(4.2,2.3,0.52),0xff768a,.thread,rot:RX(0.21),seg:22)
    }
    func blueFace() {
        // A domed terminal with a soft, double-stitched welt and luminous inlays.
        let screen=V(0,-3,34)
        let rad=V(43.2,25.9,11.4)
        let exponent:Float=0.615
        let k=2/exponent
        func glass(_ x:Float,_ y:Float)->Float {
            let sum=powf(abs(x)/rad.x,k)+powf(abs(y+3)/rad.y,k)
            return screen.z+rad.z*powf(max(0,1-sum),1/k)
        }
        bulb(1,screen-V(0,0,2.2),rad+V(1.5,1.45,0),0x222e8b,.satin,power:exponent,seg:76)
        bulb(1,screen,rad,0x10225a,.glass,power:exponent,seg:96) {p,n in
            let t=0.64*smooth(5,-24,p.y)
            let base=blend(rgb(0x101442),rgb(0x13419a),t)
            let warm=gaussian(abs(p.x)-32,p.y+14,8.3,4.4)
            return (blend(base,rgb(0xd569a4),warm*0.6),1)
        }
        func rimPoint(_ t:Float, inset:Float)->V {
            let x=signedPow(cos(t),exponent)*(rad.x-inset)
            let y=signedPow(sin(t),exponent)*(rad.y-inset)-3
            return V(x,y,glass(x,y)+0.17)
        }
        let rim=(0...144).map { i in rimPoint(Float(i)*2*Float.pi/144,inset:0.8) }
        tube(1,rim,0.52,0x617fe5,.satin,round:false)
        for j in 0..<62 {
            let t=Float(j)*2*Float.pi/62
            let a=rimPoint(t+0.012,inset:1.77)
            let b=rimPoint(t+0.055,inset:1.77)
            tube(1,[a,b],0.205,0x6b82c4,.thread,round:false,sides:6)
        }
        func led(_ bone:Int,_ x1:Float,_ y1:Float,_ x2:Float,_ y2:Float) {
            var line=[V]()
            for j in 0...12 {
                let t=Float(j)/12
                let x=lerp(x1,x2,t),y=lerp(y1,y2,t)
                line.append(V(x,y,glass(x,y)+0.19))
            }
            tube(bone,line,2.5,0x3bd4ff,.glow)
            tube(bone,line.map{$0+V(0,0,1.64)},1.43,0xacffff,.glow)
        }
        led(8,-18.5,6.6,-8,-3)
        led(8,-8,-3,-18.5,-12.6)
        led(9,3.4,-11.4,19,-11.4)
        led(18,-21,-4.6,-7.8,-4.6)
        for s:Float in [-1,1] {
            for j in 0...2 {
                let x=s*30+Float(j-1)*3.2
                let a=V(x-0.54,-15.7,glass(x-0.54,-15.7)+0.33)
                let b=V(x+0.39,-12.95,glass(x+0.39,-12.95)+0.33)
                tube(1,[a,b],0.6,0xff94bb,.glow)
            }
        }
        // Four-point woven chest star.
        let star=(0...48).map{ i -> V in
            let a=Float(i)*2*Float.pi/48
            let x=5.6*powf(cos(a),3), y=6.25*powf(sin(a),3)-5.0
            let z=26.7-0.014*(x*x+y*y)
            return V(x,y,z)
        }
        tube(0,star,0.92,0xaff6ff,.thread,round:false)
    }
}
func makePlush(_ id:Friend)->Artwork {
    let b=PlushBuilder(id == .blue)
    b.shapeHead()
    b.dressBody()
    if id == .peach {b.peachFace()} else {b.blueFace()}
    return b.finish()
}
