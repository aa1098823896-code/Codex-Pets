import Foundation
import simd

// World-space interaction. Both the studio and the floating windows use this
// inverse of pixelVertex, so feet, snout and paws move with a bouncing actor.
enum TouchMap {
    static func point(_ q:Point,_ p:Pose)->Point {
        let v=q-Point(p.sway,78+p.jump)
        let c=cos(p.roll),s=sin(p.roll)
        return Point(c*v.x+s*v.y,c*v.y-s*v.x+78)
    }
    static func solid(_ q:Point, in g:PixelGrid)->Bool {
        let x=Int(floor((q.x+129)/2))-64
        let y=111-Int(floor((224-q.y)/2))
        return g.get(x,y)>=0
    }
    static func response(_ q:Point, _ id:Friend, _ p:Pose)->Move {
        let n=point(q,p)
        let dx=id == .ink ? -14*(1-abs(p.run))+p.run*21-28*p.lean : -65*p.lean+p.lookX*7
        let dy=id == .ink ? 98-16*p.crouch-43*p.sleep-11*p.sit:109-16*p.crouch-p.sit*10-p.sleep*11
        if p.sleep>0.25 {return .yawn}
        if n.y>dy+17 {return .pat}
        if n.y>dy-32 {return abs(n.x-dx)>18 ? .shy:.charm}
        if n.y<22 {return .bounce}
        if abs(n.x)>29 {return .wave}
        return .tickle
    }
}
// The same four throws feed the floating star, the ensemble preview and video.
struct RelayBeat {
    static let route:[Friend]=[.peach,.blue,.ink,.blue,.peach]
    static let segment=1.56
    static let duration=Double(route.count-1)*segment
    let index:Int, source:Friend, destination:Friend
    let progress:Float
    let start:Double
    init?(_ time:Double) {
        guard time>=0 && time<RelayBeat.duration else {return nil}
        let k=min(RelayBeat.route.count-2,Int(time/RelayBeat.segment))
        index=k
        start=Double(k)*RelayBeat.segment
        source=RelayBeat.route[k]
        destination=RelayBeat.route[k+1]
        progress=clamp(Float((time-start-0.39)/0.88))
    }
    func location(_ from:Point,_ to:Point,scale:Float)->Point {
        from+(to-from)*progress+Point(0,scale*(53+172*arc(progress)))
    }
    func marks(_ pos:Point,_ r:Float)->[Mark] {
        let x=pos.x,y=pos.y
        let a=progress*turn*(source.rawValue<destination.rawValue ? -1:1)
        return [Mark(x,y,r*1.7,r*1.7,0xffb542,0.52,0),
                Mark(x,y,r*1.10,r*1.10,0xb15a2f,1,6,a),
                Mark(x,y,r,r,0xffce42,1,6,a),Mark(x-0.16*r,y+0.18*r,0.24*r,0.24*r,0xfffae1,1,4)]
    }
}
// Only a moving pointer attracts attention. A pointer parked near a companion
// eases back to neutral so the long-term resting position is always upright.
struct Attention {
    private var last:Point?
    private var moved:Double=0
    mutating func weight(_ q:Point,at now:Double)->Float {
        if let v=last {
            if simd_length_squared(q-v)>3 {moved=now;last=q}
        } else {last=q;return 0}
        return smooth(3.1,1.85,Float(now-moved))
    }
}
