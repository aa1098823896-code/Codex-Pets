import Foundation
import simd

typealias Point = SIMD2<Float>
let turn: Float = .pi * 2

enum Move: String, CaseIterable {
    case idle, right, left, wave, jump, fail, wait, work, review
    case pat, tickle, shy, snuggle, eat, bow, agree, decline, peek
    case sleep, yawn, stretch, sneeze, sit, listen
    case bounce, twirl, flip, float, dance, clap, juggle, celebrate
    case charm, flourish, ensemble, pass, catchBall, carried, land, round
    var duration:Float {
        switch self {
        case .idle: return 4.4
        case .right,.left: return 0.62
        case .wave: return 1.76
        case .jump: return 1.03
        case .fail: return 2.36
        case .wait: return 2.70
        case .work: return 2.5
        case .review: return 2.64
        case .pat: return 1.68
        case .tickle: return 1.82
        case .shy: return 2.1
        case .snuggle: return 2.7
        case .eat: return 2.85
        case .bow: return 1.84
        case .agree: return 1.45
        case .decline: return 1.38
        case .peek: return 2.64
        case .sleep: return 5.6
        case .yawn: return 2.77
        case .stretch: return 3.15
        case .sneeze: return 1.95
        case .sit: return 3.85
        case .listen: return 2.62
        case .bounce: return 2.48
        case .twirl: return 1.85
        case .flip: return 1.48
        case .float: return 3.9
        case .dance: return 4
        case .clap: return 2.45
        case .juggle: return 4.25
        case .celebrate: return 2.65
        case .charm: return 3.35
        case .flourish: return 3.68
        case .ensemble: return 6
        case .pass,.catchBall: return 1.35
        case .carried: return 1.8
        case .land: return 0.62
        case .round: return 4.1
        }
    }
    func title(_ id:Friend)->String {
        switch self {
        case .idle:return "自在呼吸"
        case .right:return "向右跑"
        case .left:return "向左跑"
        case .wave:return "挥手"
        case .jump:return "跳一下"
        case .fail:return "小沮丧"
        case .wait:return "等一等"
        case .work:return "开工"
        case .review:return "仔细检查"
        case .pat:return "摸摸头"
        case .tickle:return "挠痒痒"
        case .shy:return "害羞"
        case .snuggle:return "抱一下"
        case .eat:return ["蜜桃软糖","星星饼干","青玉团子"][id.rawValue]
        case .bow:return ["提裙礼","收到指令","拱爪作揖"][id.rawValue]
        case .agree:return "点点头"
        case .decline:return "摇摇头"
        case .peek:return "捉迷藏"
        case .sleep:return "入睡"
        case .yawn:return "打哈欠"
        case .stretch:return "伸懒腰"
        case .sneeze:return "打喷嚏"
        case .sit:return "坐一会"
        case .listen:return "侧耳听"
        case .bounce:return "连跳三下"
        case .twirl:return "转个圈"
        case .flip:return "空翻"
        case .float:return "失重漂浮"
        case .dance:return "摇摆舞"
        case .clap:return "拍拍手"
        case .juggle:return "抛接球"
        case .celebrate:return "撒彩纸"
        case .charm:return ["桃花飞吻","星环解码","金印生辉"][id.rawValue]
        case .flourish:return ["乘云花雨","星轨跃迁","踏云巡游"][id.rawValue]
        case .ensemble:return "三重奏"
        case .pass:return "传球"
        case .catchBall:return "接球"
        case .carried:return "拎起来"
        case .land:return "软着陆"
        case .round:return "四处看看"
        }
    }
    static let categories:[(String,[Move])] = [
        ("招牌",[.charm,.flourish,.juggle,.dance,.flip,.twirl,.bounce,.float,.celebrate]),
        ("亲近",[.wave,.pat,.tickle,.shy,.snuggle,.eat,.bow,.peek,.clap]),
        ("生活",[.sit,.stretch,.sneeze,.listen,.yawn,.sleep,.agree,.decline,.round]),
        ("日常",[.idle,.right,.left,.jump,.fail,.wait,.work,.review])
    ]
}
extension Friend {
    var accent:Int { [0xfc769e,0x5e8fff,0xffb755][rawValue] }
    var secondary:Int { [0xffd7a0,0x6ae9ff,0x53e5cb][rawValue] }
}
func pulse(_ center:Float,_ width:Float,_ t:Float)->Float {
    smooth(1,0,abs(t-center)/width)
}
func gate(_ start:Float,_ up:Float,_ down:Float,_ end:Float,_ t:Float)->Float {
    smooth(start,up,t)*smooth(end,down,t)
}
func cycle(_ t:Float)->Float { t-floorf(t) }
func arc(_ u:Float)->Float { let x=clamp(u);return 4*x*(1-x) }
private func breathBlink(_ t:Float,_ id:Friend)->Float {
    let c=cycle(t/8.73+Float(id.rawValue)*0.17)
    return max(pulse(0.27,0.013,c),pulse(0.789,0.014,c),pulse(0.826,0.009,c)*0.84)
}
enum Motion {
    // A continuous timeline shared by the desktop, studio, export and tests.
    // position is in seconds. The gaze vector is in screen axes with +Y upwards.
    static func sample(_ id:Friend,_ move:Move,_ position:Float, clock:Float,
                       gaze:Point = .zero, atlas:Bool=false) -> Pose {
        let t=position, u=clamp(t/move.duration), a=u*turn
        let b=Float(id.rawValue)
        let phase=clock*(id == .peach ? 2.07 : id == .blue ? 2.51 : 1.74)+b*1.91
        let wrist:Float=id == .ink ? 0.73:1
        var p=Pose(time:clock,lookX:gaze.x,lookY:gaze.y,blink:atlas ? 0:breathBlink(clock,id),
                   breath:sin(phase),tilt:0,nod:0.016*cos(phase))
        p.wiggle=0.08*sin(phase*1.27)
        let soft=gate(0,0.16,0.79,1,u)
        let early=gate(0,0.09,0.84,1,u)
        let modest=0.72*soft
        let v=sin(2*a)
        let crest=pulse(0.5,0.5,u)
        switch move {
        case .idle:
            if atlas { p.breath=sin(a);p.tilt=0;p.blink=pulse(0.5,0.14,u);p.nod=0.044*cos(a) }
            else {
                p.lean=0
                p.left=0.038*(sin(phase+0.76)+1)
                p.right=0.038*(sin(phase-0.76)+1)
            }
        case .right,.left:
            let d:Float=move == .right ? 1:-1
            p.stride=t*turn/move.duration;p.run=d
            p.lookX = -0.105*d;p.lookY=0.06
            p.breath=0.61*cos(2*a);p.nod=0.03+0.045*cos(2*a)
            p.lean = -0.087*d;p.sway=d*2
            p.stretch=0.19*cos(2*a)
            p.smile=0.43;p.wiggle=sin(a-0.4)
            p.jump=3.42*powf(abs(sin(a)),4)
        case .wave:
            let f=atlas ? gate(-0.06,0.31,0.73,1.1,u):soft
            p.right=f;p.wave=sin(a*(atlas ? 1.5:2.65)-1.32)*f
            p.lean=0.066*f;p.tilt=0.13*f
            p.smile=0.9*f;p.blush=0.37*f;p.wiggle=p.wave
            p.blink=max(p.blink,pulse(0.62,0.068,u))
        case .jump,.bounce,.flip:
            let hops:Float=move == .bounce ? 3:1
            let r = move == .bounce ? cycle(min(0.999999,u)*hops):u
            let air=clamp((r-0.20)/0.59)
            let effort:Float=move == .bounce ? 0.7+0.15*floorf(3*u):1
            let h:Float=atlas ? 23:(move == .flip ? 60 : 44)
            let squash=pulse(0.14,0.124,r)+0.8*pulse(0.84,0.107,r)
            p.crouch=0.59*squash;p.airborne=gate(0.185,0.33,0.65,0.81,r)
            p.jump=h*effort*arc(air)
            p.stretch=0.71*pulse(0.263,0.11,r)+0.42*pulse(0.74,0.095,r)
            p.open=p.airborne;p.left=0.42*p.airborne;p.right=p.left
            p.smile=p.airborne;p.mouth=0.85*p.airborne;p.lookY=0.22*p.airborne
            p.nod=0.2*squash;p.wiggle=sin(air*turn)
            if move == .flip {p.roll=turn*smooth(0.02,0.98,air);p.open*=0.6;p.sway=10*sin(air*turn)}
        case .fail:
            let sag=gate(0.03,0.35,0.67,1.03,u)
            p.crouch=0.66*sag;p.sit=0.36*sag;p.smile = -sag
            p.lookY = -0.42*sag;p.nod=0.24*sag+0.15*pulse(0.35,0.07,u)
            p.blink=max(p.blink,gate(0.21,0.32,0.48,0.66,u))
            p.tilt = -0.16*sag+0.05*early*sin(a*3);p.wiggle = -sag
            p.hug=0.53*sag;p.left=0.16*sag;p.right=p.left
        case .wait:
            let f=atlas ? 0.57+0.41*crest : soft
            p.tilt=0.20*f+0.08*sin(a);p.hug=0.84*f
            p.left=(0.43+0.22*sin(a*2))*f;p.right=p.left
            p.sit=0.24*f;p.lookY=0.32*f;p.wiggle=f*sin(2*a)
            p.stretch=0.36*f*cos(2*a);p.smile=0.48*f
        case .work:
            let f=atlas ? 1 : early
            let tap=sin((atlas ? 2:4)*a+0.2)
            p.lookY = -0.44*f;p.lookX=0.19*sin(a)*f
            p.hug=0.69*f;p.left=(0.56+0.39*tap)*f*wrist
            p.right=(0.56-0.39*tap)*f*wrist
            p.tilt=0.064*tap*f;p.lean=0.035*f*tap
            p.nod=0.083*f+0.042*tap;p.wiggle=tap*f;p.power=0.48*f
        case .review:
            let f=atlas ? 0.85+0.15*crest:soft
            p.lookX=0.58*f*sin(a-1.03);p.lookY = -0.39*f+0.19*f*cos(a)
            p.tilt=0.15*f*sin(a-0.5);p.right=0.71*f*wrist;p.hug=0.46*f
            p.blink=max(p.blink,pulse(0.74,0.084,u));p.nod=0.22*pulse(0.85,0.12,u)
            p.smile=pulse(0.86,0.17,u)
        case .pat:
            p.blink=early;p.tilt=0.17*sin(a*1.4)*soft;p.lookY=0.21*soft
            p.blush=soft;p.smile=soft;p.sit=0.52*soft;p.wiggle=v*soft
            p.crouch=0.28*pulse(0.18,0.18,u);p.hug=0.66*soft
        case .tickle:
            let r=sin(a*5)
            p.blink=soft;p.smile=early;p.blush=early;p.mouth=soft*(0.81+0.18*r)
            p.tilt=0.18*r*soft;p.lean=0.09*soft*v;p.crouch=0.45*soft*abs(r)
            p.left=soft*clamp(0.61+0.43*r);p.right=soft*clamp(0.61-0.43*r)
            p.wiggle=r;p.lookY=0.34*soft
        case .shy:
            p.blink=gate(0.13,0.24,0.54,0.68,u);p.smile=soft;p.tilt = -0.2*soft
            p.blush=early;p.lookX = -0.37*soft;p.lookY = -0.35*soft
            p.hug=0.77*soft;p.left=soft*0.99;p.right=soft*0.86
            p.sit=0.24*soft;p.lean=0.072*v*soft
        case .snuggle:
            let close=gate(0.18,0.44,0.78,0.98,u)
            p.open=gate(0,0.14,0.21,0.44,u);p.hug=close
            p.left=0.46*soft;p.right=p.left;p.tilt=0.21*close;p.blink=close
            p.sit=0.54*close;p.smile=soft;p.blush=close;p.nod=0.095*close
            p.wiggle=sin(3*a)*soft
        case .eat:
            let chew=gate(0.32,0.44,0.69,0.79,u)
            let bite=0.5+0.5*sin(6*a)
            p.mouth=gate(0.23,0.32,0.37,0.47,u)+0.70*chew*bite
            p.hug=0.94*soft;p.left=0.87*soft;p.right=p.left
            p.nod=0.098*soft+0.12*chew*bite;p.lookY = -0.46*early
            p.blink=gate(0.37,0.45,0.84,0.91,u);p.smile=soft;p.blush=soft
            p.wiggle=sin(4*a)*chew;p.stretch=0.59*pulse(0.85,0.12,u)
        case .bow:
            let bow=gate(0.1,0.46,0.59,0.94,u)
            p.left=0.52*early;p.right=p.left;p.hug=(id == .peach ? 0.24:0.93)*early
            p.open=id == .peach ? 0.72*soft:0;p.blink=bow
            p.nod=0.65*bow;p.crouch=0.61*bow;p.tilt=0;p.lookY=0;p.lookX=0;p.smile=0.71*soft
        case .agree,.decline:
            let yes=move == .agree
            p.nod=yes ? (0.12-0.24*cos(2.6*a))*soft:0
            p.lookX=yes ? 0:0.49*sin(2.6*a)*soft
            p.tilt=yes ? 0.03:0.08*soft*sin(2.6*a+0.63)
            p.smile=yes ? 0.85*soft:-0.59*soft;p.blink=pulse(0.52,0.086,u)
            p.stretch=yes ? 0.32*cos(2.6*a)*soft:0
        case .peek:
            let search=gate(0.29,0.45,0.77,0.85,u)
            p.hug=soft*0.83;p.left=soft*(0.91-0.77*search);p.right=soft*0.87
            p.blink=soft*(1-search);p.tilt=0.26*search;p.lean=0.15*search
            p.crouch=0.48*soft;p.smile=soft;p.lookX=0.23*search;p.wiggle=search
        case .sleep:
            let s=smooth(0,0.9,t)
            p.blink=s;p.smile=0.35*s;p.sit=s;p.sleep=s
            p.tilt = -0.20*s+0.023*sin(t*1.9);p.breath=sin(t*1.82)
            p.nod=0.11*s+0.042*sin(t*1.82+0.45);p.lookX=0;p.lookY=0
        case .yawn:
            p.sit=0.51*soft;p.wiggle=0.35*v*soft;p.blink=soft;p.mouth=crest
            p.right=0.86*soft;p.hug=0.55*soft;p.tilt=0.21*soft;p.lookY=0.67*crest
            p.stretch=crest;p.smile=0.41*crest;p.nod=0.19*pulse(0.84,0.14,u)
        case .stretch:
            p.blink=soft;p.open=soft;p.left=modest;p.right=modest
            p.lean=0.18*sin(a-0.31)*soft;p.tilt=0.08*sin(a)*soft
            p.stretch=0.96*soft;p.lookY=0.54*soft;p.smile=soft
            p.crouch=0.31*pulse(0.89,0.11,u)
        case .sneeze:
            let ah=pulse(0.34,0.34,u),choo=pulse(0.59,0.113,u)
            p.nod=0.61*choo-0.36*ah;p.crouch=0.91*choo;p.stretch=ah
            p.blink=gate(0.41,0.54,0.68,0.79,u);p.mouth=ah+choo;p.hug=0.75*choo
            p.left=0.91*choo;p.right=p.left;p.wiggle=0.77*sin(4*a)*soft;p.tilt=0.14*pulse(0.82,0.15,u)
        case .sit:
            p.sit=soft;p.tilt=0.087*soft*cos(a);p.lookY=0.24*soft
            p.nod=0.095*soft*v;p.smile=modest;p.wiggle=soft*sin(3*a)
        case .listen:
            p.tilt=0.31*soft;p.lean=0.115*soft;p.lookY=0.33*soft
            p.left=0.86*soft;p.wave=0.55*soft;p.blink=max(p.blink,pulse(0.61,0.07,u))
            p.wiggle=soft*sin(3*a);p.stretch=0.43*soft
        case .twirl:
            p.spin=turn*smooth(0.11,0.87,u);p.open=soft;p.left=0.33*soft;p.right=0.76*soft
            p.stretch=0.57*sin(2*a)*soft;p.tilt=0.13*soft;p.jump=11*arc((u-0.16)/0.62)
            p.airborne=0.54*soft;p.smile=soft;p.wiggle=sin(a)
        case .float:
            p.jump=soft*(32+7*sin(2*a));p.airborne=soft
            p.lean=0.12*soft*sin(a);p.roll=0.18*soft*sin(a)
            p.tilt=0.1*v;p.open=soft;p.wave=v;p.smile=soft;p.lookY=0.44*soft
            p.left=soft*(0.42+0.28*v);p.right=soft*(0.42-0.28*v);p.wiggle=v
        case .dance,.ensemble:
            let performance=move == .ensemble
            let beat=t*turn*2
            let lead=performance ? gate(b*2,b*2+0.18,min(5.42,b*2+1.67),min(5.67,b*2+2.0),t) : 0
            let q=sin(beat*0.5+(performance ? b*0.91:0))
            let lift=smooth(0,1,-cos(beat))
            p.lean=0.147*q*early;p.sway=6.5*q*early;p.tilt = -0.18*q*early
            p.left=clamp(0.47+0.42*q+0.45*lead)*early
            p.right=clamp(0.47-0.42*q+0.45*lead)*early;p.wave=sin(beat)*early
            p.crouch=0.31*(1-lift)*early;p.jump=(4+11*lead)*lift*early
            p.hug=performance ? 0.57*early*(1-lead):0
            p.airborne=lift*early*0.53;p.nod=0.093*early*cos(beat)
            p.smile=early;p.mouth=0.85*lead*lift;p.wiggle=sin(beat);p.power=lift*early
            if performance { p.spin=turn*smooth(4.71,5.49,t);p.jump+=15*pulse(5.56,0.25,t) }
        case .clap:
            let close=0.5-0.5*cos(a*4)
            p.hug=early*(0.19+close*0.81);p.left=0.59*early;p.right=p.left
            p.smile=early;p.blink=max(p.blink,pulse(0.46,0.096,u))
            p.nod=0.11*close*early;p.stretch=0.26*close*early;p.wiggle=sin(a*4)
        case .juggle:
            let r=sin(3*a)
            p.lookX=0.57*r*early;p.lookY=(0.62-0.51*abs(r))*early
            p.left=(0.62+0.27*r)*early;p.right=(0.62-0.27*r)*early
            p.open=0.45*early;p.wave=cos(6*a);p.tilt = -0.11*r;p.wiggle=r
            p.smile=early;p.stretch=0.26*cos(6*a)*early
        case .celebrate:
            let f=pulse(0.35,0.27,u)
            p.crouch=0.48*pulse(0.11,0.1,u)+0.46*pulse(0.61,0.11,u)
            p.jump=34*arc((u-0.17)/0.38);p.airborne=f;p.left=soft;p.right=soft
            p.open=soft;p.wave=cos(4*a);p.smile=soft;p.mouth=early;p.lookY=0.41*soft
            p.wiggle=sin(4*a);p.blush=f
        case .charm:
            let release=smooth(0.35,0.57,u)
            p.power=soft;p.wiggle=v*soft;p.blush=soft
            switch id {
            case .peach:
                p.smile=soft;p.tilt=0.17*soft;p.blink=gate(0.1,0.25,0.36,0.54,u)
                p.hug=soft*(1-release);p.left=0.89*soft;p.right=p.left;p.open=release*soft
                p.mouth=pulse(0.375,0.18,u);p.lookY=0.39*release*soft;p.stretch=release*soft
            case .blue:
                p.lookX=sin(a*1.75)*0.47*soft;p.lookY=cos(a*1.75)*0.35*soft
                p.left=soft*(0.51+0.40*v);p.right=soft*(0.51-0.40*v)
                p.hug=0.53*soft;p.wave=v;p.tilt=0.079*soft*v;p.jump=9*soft
            case .ink:
                p.nod=0.30*early*cos(a*1.62);p.left=0.6*soft;p.right=0.6*soft
                p.hug=0.88*soft;p.sit=0.56*soft;p.blink=gate(0.06,0.23,0.36,0.58,u)
                p.lookY=0.31*release*soft;p.smile=soft
            }
        case .flourish:
            p.jump=soft*(25+9*v);p.airborne=soft;p.power=soft;p.smile=soft
            p.sway=11*soft*sin(a);p.wiggle=sin(a*3)*soft;p.lookY=0.21*soft
            switch id {
            case .peach:
                p.roll=0.25*sin(a)*soft;p.open=soft;p.tilt=0.17*soft
                p.left=soft*0.82;p.right=soft*0.54;p.wave=v;p.blush=soft
            case .blue:
                p.spin=2*turn*smooth(0.16,0.83,u);p.open=soft
                p.left=0.6*soft;p.right=0.6*soft;p.roll=0.21*v*soft
                p.jump+=12*crest;p.stretch=v*soft
            case .ink:
                p.run=0.86*early*sin(a);p.stride=t*turn*1.94
                p.tilt=0.10*v;p.nod=0.071*sin(5*a)*early;p.mouth=0.43*soft
                p.jump+=6*abs(sin(a*5))*early
            }
        case .pass,.catchBall:
            let pass=move == .pass
            let touch=pulse(pass ? 0.4:0.52,0.32,u)
            p.hug=(pass ? 1-smooth(0.24,0.54,u):smooth(0.38,0.68,u))*early
            p.open=early*(1-p.hug);p.left=early*0.81;p.right=p.left
            p.stretch=touch;p.nod = -0.21*touch;p.smile=early;p.wiggle=touch
        case .carried:
            p.crouch=0.12;p.open=0.87;p.airborne=1;p.tilt=0.1*sin(7*t)
            p.wave=sin(11*t);p.wiggle=cos(8*t);p.mouth=0.74;p.stride=6*t
            p.left=0.46+0.38*sin(11*t);p.right=0.46-0.38*sin(11*t)
        case .land:
            p.crouch=0.71*pulse(0.16,0.16,u)+0.12*pulse(0.64,0.14,u)
            p.stretch=0.44*pulse(0.38,0.19,u);p.blink=pulse(0.15,0.15,u)
            p.wiggle=v*soft;p.lean=0.038*v*soft
        case .round:
            p.lookX=sin(a)*early;p.lookY=cos(a)*early;p.tilt=0
            p.wiggle=sin(a*1.3)*soft
        }
        return p
    }
}
extension Pose {
    func blending(to p: Pose, _ w:Float) -> Pose {
        if w>=1 {return p}
        if w<=0 {return self}
        func angle(_ a:Float,_ b:Float) -> Float {
            a + atan2(sin(b-a),cos(b-a))*w
        }
        var o=p
        o.lookX=lerp(lookX,p.lookX,w);o.lookY=lerp(lookY,p.lookY,w)
        o.blink=lerp(blink,p.blink,w);o.breath=lerp(breath,p.breath,w)
        o.tilt=lerp(tilt,p.tilt,w);o.nod=lerp(nod,p.nod,w);o.lean=lerp(lean,p.lean,w)
        o.smile=lerp(smile,p.smile,w);o.blush=lerp(blush,p.blush,w);o.mouth=lerp(mouth,p.mouth,w)
        o.crouch=lerp(crouch,p.crouch,w);o.stretch=lerp(stretch,p.stretch,w)
        o.airborne=lerp(airborne,p.airborne,w);o.jump=lerp(jump,p.jump,w)
        o.run=lerp(run,p.run,w);o.stride=angle(stride,p.stride)
        o.left=lerp(left,p.left,w);o.right=lerp(right,p.right,w);o.open=lerp(open,p.open,w)
        o.hug=lerp(hug,p.hug,w);o.wave=lerp(wave,p.wave,w);o.sit=lerp(sit,p.sit,w)
        o.sleep=lerp(sleep,p.sleep,w);o.wiggle=lerp(wiggle,p.wiggle,w)
        o.spin=angle(spin,p.spin);o.roll=angle(roll,p.roll)
        o.sway=lerp(sway,p.sway,w);o.power=lerp(power,p.power,w)
        return o
    }
}

enum AtlasMotion {
    static let counts=[6,8,8,4,5,8,6,6,6,8,8]
    static let palette:[Move]=[.idle,.right,.left,.wave,.jump,.fail,.wait,.work,.review]
    static func sample(_ id:Friend, row:Int, col:Int) ->Pose {
        if row>=9 {
            let a=Float((row-9)*8+col) * .pi/8
            return Pose(lookX:sin(a),lookY:cos(a))
        }
        if row==0 && (col==0 || col==6) {return Pose()}
        let m=palette[row]
        let progress:Float
        switch m {
        case .jump:progress=[0.13,0.31,0.49,0.681,0.977][col]
        case .wave:progress=[0.03,0.366,0.643,0.96][col]
        case .fail:progress=Float(col)/7
        default: progress=Float(col)/Float(counts[row])
        }
        var p=Motion.sample(id,m,progress*m.duration,clock:progress*m.duration,atlas:true)
        if m == .wave {
            p.right=[0.08,1,0.91,0.08][col]
            p.wave=[0,0.94,-0.73,0][col]
            p.tilt=[0.02,0.116,0.053,0.02][col]
        }
        return p
    }
}
