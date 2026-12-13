import Foundation
import simd

func posePlush(_ p:Pose, _ id:Friend)->[Mat] {
    let blue=id == .blue
    let gait=abs(p.run), foot=sin(p.stride)
    let look=V(p.lookX,p.lookY,0)
    let rise=p.stretch*4+p.breath*1.1-p.crouch*12-p.sit*10-p.sleep*2+abs(foot)*gait*3.1
    let bodyAngle=p.lean+0.06*p.lookX*(-1)+0.036*sin(p.stride)*gait
    let twist=0.15*look.x+0.81*p.run
    let base=T(V(0,41+rise,0))*RZ(bodyAngle)*RY(twist)
    let scaleY=1-p.crouch*0.22+p.stretch*0.08+p.breath*0.021-p.sleep*0.15
    var bones=Array(repeating:identity,count:19)
    bones[0]=base*S(V(1.0+p.crouch*0.10+p.breath*0.01,scaleY,1+p.crouch*0.18))
    let shake=gait*0.03*sin(p.stride)
    let roll:Float=p.tilt+shake
    let yaw=0.59*look.x+0.38*p.run
    let pitch=p.nod-0.48*look.y+0.18*p.sleep+0.03*gait
    var headOffset=V(look.x*4, (blue ? 67.5 : 68.4)+2.5*look.y+p.breath*0.39,1.7)
    headOffset.y+=p.stretch*2-p.crouch*5-p.sleep*8
    let squash:Float=p.crouch*0.068+p.sleep*0.042-p.stretch*0.029
    // Keep the head level in screen space regardless of the supporting shoulder.
    // Only explicit expression tracks (not breathing, neutral gaze, or thumbnails) roll it.
    let neck=T(base.point(headOffset))
    let head=neck*RZ(roll)*RY(twist+yaw)*RX(pitch)*S(V(1+squash*0.53,1-squash,1+squash*0.38))
    bones[1]=head
    for j in 0...1 {
        let s:Float=j==0 ? -1:1
        let arm=j==0 ? p.left : p.right
        // Pose the paw in front of the cheek when waving. This keeps it visible
        // without cutting through the oversized cloud head in three-quarter view.
        let lift=clamp(arm)
        let beat=s*foot*gait
        let sx=s*(23.5+1.3*p.crouch+3.0*p.open+3*lift)
        let shoulder=V(sx,11-4*p.crouch,5+7*p.hug+6*lift+3*p.open)
        let relax:Float=0.42+0.12*p.sleep+0.17*p.airborne+0.065*p.breath
        let natural=V(s*sin(relax),-cos(relax)*cos(beat),0.05-sin(beat))
        let wide=V(s,0.08+p.wave*0.25,0.25)
        let waving=V(s*(0.77-0.37*p.wave),0.42+0.49*p.wave,0.83)
        var aim=blend(natural,wide,p.open)
        aim=blend(aim,waving,lift)
        let hold=V(-s*(0.51-0.19*lift),-0.33+0.72*lift,0.91)
        aim=blend(aim,hold,p.hug)
        let align=Mat(simd_quatf(from:V(0,-1,0),to:simd_normalize(aim)))
        let length:Float=1+0.16*lift*(1-p.hug)+0.07*p.open
        bones[2+j]=base*T(shoulder)*align*S(V(1,length,1))
        let swinging=s*foot
        let strideHeight=13*max(0,-s*cos(p.stride))*gait
        let kick=0.84*p.sit+0.5*p.airborne
        let legX=s*(15+3.2*p.crouch+2*p.sit)
        let z=2+p.sit*20+gait*(-swinging*21)
        let footY=9.45+strideHeight+4*p.sit+4.8*abs(swinging)*gait+max(0,-swinging)*p.airborne*3
        let hip=V(legX,25+rise*0.48,-2)
        let toe=V(s*(16.9+3.8*p.crouch+3*p.sit),footY,z)
        let axis=toe-hip
        let pitch=atan2(-axis.z,-axis.y)
        let legs=RY(0.88*p.run)
        bones[4+j]=legs*T(hip)*RX(pitch)*S(V(1,max(0.60,simd_length(axis)/16.5),1))
        bones[6+j]=legs*T(toe)*RX(kick-0.53*gait*swinging+0.15*s*p.airborne)*RY(0.12*s)
    }
    for j in 8..<bones.count {bones[j]=head}
    let shut=clamp(p.blink)
    if blue {
        let shift=V(2.4*look.x,2*look.y,0)
        let pupil=V(-13,-3,45)
        bones[8]=head*T(shift)*pivot(pupil, RZ(p.smile*0.15)*S(V(1,1-0.975*shut,1)))*T(V(0,0,-10*smooth(0.69,0.98,shut)))
        bones[18]=head*T(shift+V(0,-2*p.smile,-12*(1-smooth(0.56,0.88,shut))))
        bones[9]=head*T(shift+V(0,6.8*shut+2.9*p.smile+0.5*p.power,0))*pivot(V(11,-11,45),RZ(0.045*p.wiggle-0.25*min(0,p.smile)))
    } else {
        let q=V(-15.6,-3,40.9)
        let height=1-0.974*shut
        bones[8]=head*T(V(0,0,-6*smooth(0.65,1,shut)))*pivot(q,S(V(1,height,1)))
        bones[18]=head*T(V(0,0,-8*(1-smooth(0.61,0.92,shut))))
        bones[9]=head*pivot(V(15,-1,40),RZ(-0.19*p.smile)*S(V(1,1.0-0.42*shut,1)))
        for j in 0...1 {
            let s:Float=j==0 ? -1:1
            let brow=V(s*14.6,11.6,40)
            let angle=0.07*p.smile+0.31*min(0,p.smile)
            bones[10+j]=head*T(V(0,p.smile+1.8*p.mouth-1.8*shut,0))*pivot(brow,RZ(s*angle))
        }
        let up=max(0,-p.smile)
        let scale:Float=1-up*1.77
        let safeY=abs(scale)<0.03 ? 0.03:scale
        bones[12]=head*T(V(0,-5*up,-5*p.mouth))*pivot(V(0,-9,40),S(V(1-0.16*up,safeY,1)))
        bones[13]=head*T(V(0,0,-10*(1-smooth(0,0.36,p.mouth))))*pivot(V(0,-12,40),S(V(0.7+0.3*p.mouth,max(0.02,p.mouth),1)))
    }
    return bones
}
