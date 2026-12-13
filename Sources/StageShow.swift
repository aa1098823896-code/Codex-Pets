import Foundation
import simd

enum Act:Int,CaseIterable {
    case touch, feed, rain, charm, journey, relay, ensemble
    var title:String { ["摸摸","喂零食","接星星","招牌秀","巡游","星星接力","三重奏"][rawValue] }
    var symbol:String { ["hand.tap","fork.knife","star.fill","sparkles","cloud.fill","arrow.left.arrow.right","music.note.list"][rawValue] }
    var length:Double {
        switch self {
        case .touch,.feed:return .infinity
        case .rain:return StarGame.end
        case .charm:return Double(Move.charm.duration)
        case .journey:return Double(Move.flourish.duration)
        case .relay:return RelayBeat.duration+Double(Move.celebrate.duration)
        case .ensemble:return 6
        }
    }
    var concert:Bool {self == .charm || self == .journey || self == .relay || self == .ensemble}
}

// Coordinates are defined once for the render pass, saved frames, and hit tests.
// Units here are physical reference pixels, +Y pointing down from the top left.
enum Bay {
    static let width:Float=1536, height:Float=864, scale:Float=2.5
    static func foot(_ id:Friend)->Point {Point(Float(308+id.rawValue*460),704)}
    static func world(_ p:Point,for id:Friend)->Point {
        let d=p-foot(id)
        return Point(d.x,-d.y)/scale
    }
    static func lane(_ p:Point)->Friend {
        Friend(rawValue:min(2,max(0,Int((p.x-78)/460))))!
    }
    static func orb(_ beat:RelayBeat)->Point {
        let a=foot(beat.source),b=foot(beat.destination)
        let q=beat.location(Point(a.x,-a.y),Point(b.x,-b.y),scale:scale)
        return Point(q.x,-q.y)
    }
    static func actor(_ id:Friend,_ act:Act,time:Double,clock:Float)->MotionFrame {
        let t=max(0,time)
        var move=Move.idle,local:Float=0
        var look=Point.zero
        if t<act.length {
            local=Float(t)
            switch act {
            case .touch:break
            case .feed:if t<Double(Move.eat.duration) {move = .eat}
            case .rain:break
            case .charm:move = .charm
            case .journey:move = .flourish
            case .ensemble:move = .ensemble
            case .relay:
                if let beat=RelayBeat(t) {
                    let q=world(orb(beat),for:id)-Point(0,106)
                    look=q/max(66,simd_length(q))
                    let s=t-beat.start
                    if id==beat.source && s<Double(Move.pass.duration) {move = .pass;local=Float(s)}
                    if id==beat.destination && s>0.52 {move = .catchBall;local=Float(s-0.52)}
                } else {move = .celebrate;local=Float(t-RelayBeat.duration)}
            }
        }
        let pose=Motion.sample(id,move,local,clock:clock,gaze:look)
        return MotionFrame(pose:pose,marks:Effects.sample(id,move,local,pose),move:move,localTime:local)
    }
    static func team(_ size:CGSize,style:Edition,act:Act,time:Double,clock:Float,
                     live:[MotionFrame]?=nil,overlays:[Mark]=[])->[(Friend,Pose,Stage)] {
        let m=Float(size.width)/width
        let top=(Float(size.height)-height*m)*0.5
        var actors=[(Friend,Pose,Stage)]()
        for id in Friend.allCases {
            let motion=live?[id.rawValue] ?? actor(id,act,time:time,clock:clock)
            let f=foot(id)
            var marks=motion.marks
            if id == .ink {
                if act == .relay,let beat=RelayBeat(time) {marks+=beat.marks(world(orb(beat),for:id),22)}
                marks+=overlays
            }
            let stage=Stage(x:f.x*m,y:f.y*m+top,scale:scale*m,marks:marks,edition:style)
            actors.append((id,motion.pose,stage))
        }
        return actors
    }
}

struct StarGame {
    struct Drop {
        let slot:Int
        let owner:Friend
        let point:Point
        let age:Float
        let radius:Float
        var marks:[Mark] {
            let q=Bay.world(point,for:.ink),r=radius/Bay.scale
            let a=age*3.8
            var m=[Mark]()
            for i in 1...4 {
                let n=Float(i)
                m.append(Mark(q.x+4*sin(a+n),q.y+n*6,r*0.27,r*0.27,0xffefab,1-0.22*n,1))
            }
            m+=[Mark(q.x,q.y,r*1.9,r*1.9,0xffc856,0.61,0),
                Mark(q.x,q.y,r*1.13,r*1.13,0x983b53,1,6,a),
                Mark(q.x,q.y,r,r,0xffc439,1,6,a),
                Mark(q.x,q.y,r*0.67,r*0.67,0xffeb7f,1,6,a),
                Mark(q.x-r*0.2,q.y+r*0.21,r*0.22,r*0.22,0xffffff,1,4)]
            return m
        }
    }
    static let count=12
    static let end:Double=19.2
    private(set) var caught=Set<Int>()
    private var seed:Int
    private var sparks=[(time:Double,point:Point)]()
    init(seed:Int=0){self.seed=abs(seed%137)}
    func available(_ time:Double)->[Drop] {
        guard time>=0 && time<StarGame.end else{return []}
        var a=[Drop]()
        for i in 0..<StarGame.count where !caught.contains(i) {
            let s=Float(time-(0.2+Double(i)*1.43))
            let duration=2.95-0.053*Float(i)
            let u=s/duration
            if u<0 || u>1 {continue}
            let lane=([1,0,2,1,2,0,1,2,1,0,2,0][i]+seed)%3
            let pet=Friend(rawValue:lane)!
            let x=Bay.foot(pet).x+92*sin(u*5+Float(i+seed)*2.14)
            let y=52+705*(u*0.55+u*u*0.45)
            a.append(Drop(slot:i,owner:pet,point:Point(x,y),age:u,radius:58-8*u))
        }
        return a
    }
    mutating func hit(_ q:Point,at time:Double)->Friend? {
        guard let win=available(time).first(where:{simd_distance($0.point,q)<$0.radius*1.39}) else{return nil}
        caught.insert(win.slot);sparks.append((time,win.point))
        return win.owner
    }
    func overlays(_ time:Double)->[Mark] {
        var m=available(time).flatMap{$0.marks}
        for spark in sparks {
            let t=Float((time-spark.time)/0.62)
            if t<0 || t>=1 {continue}
            let base=Bay.world(spark.point,for:.ink)
            for k in 0..<11 {
                let a=turn*Float(k)/11
                let q=base+Point(cos(a),sin(a))*(8+45*t)+Point(0,-20*t*t)
                m.append(Mark(q.x,q.y,6,6,k%2==0 ? 0xffc235:0xfffee7,1-t,1,a))
            }
        }
        return m
    }
}
