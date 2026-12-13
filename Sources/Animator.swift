import Foundation
import simd

struct MotionFrame {
    var pose:Pose
    var marks:[Mark]
    var move:Move
    var localTime:Float
}

// The simulation runs in elapsed time, independently of the monitor's refresh.
// Switching displays, crossing the menu bar, and pausing a display link do not
// change gesture lengths or the phase of synchronized exchanges.
final class Animator {
    let id:Friend
    private(set) var move:Move = .idle
    private(set) var repeatForever=false
    private(set) var start:Double=0
    private var previous=Pose()
    private var blendDuration:Float=0
    private var lastNow:Double?
    private var lastPose=Pose()
    private var gaze=Point.zero
    var nextChoice=Double.greatestFiniteMagnitude
    var drag=Point.zero
    var locked=false
    var actionEnd:Double {
        if move == .sleep || move == .idle || move == .carried || repeatForever {return .infinity}
        let repeats=move == .left || move == .right ? 4.0:1
        return start+Double(move.duration)*repeats
    }
    init(_ friend:Friend) {id=friend}
    func trigger(_ gesture:Move, now:Double, loop:Bool=false, instant:Bool=false) {
        previous=lastPose
        start=now
        move=gesture; repeatForever=loop
        blendDuration=instant ? 0:(gesture == .land ? 0.07:gesture == .idle ? 0.25:0.13)
        nextChoice=now+Double.random(in:24...48)
    }
    func update(_ now:Double, target:Point = .zero, auto:Bool=false)->MotionFrame {
        let delta=Float(min(0.10,max(0,now-(lastNow ?? now))))
        lastNow=now
        if now>=actionEnd { trigger(.idle,now:now) }
        if auto && now>nextChoice && move == .idle && !locked {
            let pool:[Move]
            switch id {
            case .peach: pool=[.yawn,.sit,.wave,.shy,.stretch,.peek,.round]
            case .blue: pool=[.listen,.peek,.work,.review,.agree,.stretch,.round]
            case .ink: pool=[.bow,.listen,.sit,.review,.stretch,.round,.agree]
            }
            trigger(pool.randomElement()!, now:now)
        }
        let elapsed=Float(max(0,now-start))
        let looped=move == .left || move == .right || repeatForever && move != .sleep
        let t=looped ? elapsed.truncatingRemainder(dividingBy:move.duration):elapsed
        let length=simd_length(target)
        let to=(move == .sleep || move == .carried) ? .zero : target/max(1,length)
        gaze+=(to-gaze)*(1-expf(-delta*11.6))
        if simd_length_squared(gaze)<0.00001 {gaze = .zero}
        let active = move == .idle || move == .listen || move == .wave || move == .sit || move == .pass || move == .catchBall
        let time=Float(now.truncatingRemainder(dividingBy:3600))
        var p=Motion.sample(id,move,t,clock:time,gaze:active ? gaze:.zero)
        if move == .carried {
            p.lean+=clamp(drag.x*0.17,-0.19,0.19)
            p.stretch=clamp(-drag.y*0.38,-0.4,0.52)
            p.tilt+=p.lean*0.65
        }
        if elapsed<blendDuration {
            p=previous.blending(to:p,smooth(0,blendDuration,elapsed))
        }
        lastPose=p
        return MotionFrame(pose:p,marks:Effects.sample(id,move,t,p),move:move,localTime:t)
    }
}

struct Flight {
    var center:Point
    var velocity:Point
    var contacts=0
    var age:Float=0
    var done=false
    mutating func advance(_ delta:Float,lower:Point,upper:Point) {
        // Substeps preserve contact stability on both 60 and 120 Hz monitors.
        var left=min(0.10,delta)
        while left>0.00001 && !done {
            let h=min(left,1/240)
            left-=h;age+=h
            velocity.y-=1740*h
            velocity.x*=expf(-0.92*h)
            center+=velocity*h
            if center.x<lower.x || center.x>upper.x {
                center.x=clamp(center.x,lower.x,upper.x)
                velocity.x *= -0.59
            }
            if center.y>upper.y {center.y=upper.y;velocity.y = -abs(velocity.y)*0.46}
            if center.y<=lower.y {
                center.y=lower.y
                velocity.y=abs(velocity.y)*0.36;velocity.x*=0.56
                contacts+=1
                if velocity.y<84 || contacts>=4 {done=true}
            }
            if age>3.5 {center.y=lower.y;done=true}
        }
    }
}
