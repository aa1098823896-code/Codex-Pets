import Foundation
import simd

enum Effects {
    // Decorations live only in the native app. Every v2 cell is exported without them.
    static func sample(_ id:Friend,_ move:Move, _ elapsed:Float,_ p:Pose)->[Mark] {
        let primary=id.accent,secondary=id.secondary
        let u=clamp(elapsed/move.duration), a=turn*u
        let f=gate(0,0.16,0.79,1,u)
        var marks=[Mark]()
        func put(_ x:Float,_ y:Float,_ r:Float,_ c:Int,_ strength:Float,
                 _ kind:Int,_ theta:Float=0,_ z:Float=200) {
            guard strength>0.018 && r>0.33 else {return}
            marks.append(Mark(x,y,r,r,c,min(1,strength),kind,theta,z:z))
        }
        func shine(_ x:Float, _ y:Float,_ r:Float,_ c:Int,_ amount:Float) {
            put(x,y,r*2.21,c,amount*0.39,0)
            put(x,y,r,c,amount,1)
            put(x,y,r*0.47,0xfffee9,amount,1)
        }
        func ball(_ x:Float,_ y:Float,_ r:Float,_ c:Int,_ strength:Float,_ star:Bool=false) {
            let shape=star ? 6:4
            put(x,y,r*1.16,0x52304c,strength,shape,a)
            put(x,y,r,c,strength,shape,a)
            put(x-r*0.23,y+r*0.25,r*0.5,0xffefa3,strength,4)
            put(x-r*0.30,y+r*0.30,r*0.27,0xffffff,strength,4)
        }
        func burst(_ count:Int,_ start:Float,_ color:Int,_ shape:Int) {
            for i in 0..<count {
                let k=Float(i)
                let t=clamp((u-start-k*0.013)/0.47)
                let q=k*2.39996
                let x=(30+66*t)*cos(q)
                let y=123+58*t-85*t*t+sin(q)*(27+39*t)
                let h=gate(0,0.22,0.55,1,t)
                put(x,y,4.3+2.9*h,i%3==0 ? secondary:color,h,shape,t*1.7-0.8)
            }
        }
        switch move {
        case .idle,.left,.right,.round,.decline,.review,.fail,.peek,.wait,.bow,.sit,.land,.carried,.listen:break
        case .wave,.agree,.stretch:
            if u>0.21 {
                let k=pulse(0.45,0.22,u)
                shine(72,105+22*u,11,secondary,k)
                shine(84,104+20*u,5,primary,pulse(0.50,0.22,u))
            }
        case .jump,.bounce,.flip:
            for i in 0..<5 {
                let x=Float(i-2)*25
                put(x,6+6*sin(a+Float(i)),6,secondary,p.airborne*0.79,1,a*0.5,-180)
            }
        case .pat,.tickle,.snuggle,.shy:
            for i in 0..<4 {
                let t=clamp((u-0.15*Float(i))/0.52)
                let side:Float=i%2==0 ? 1:-1
                let x=side*(34+17*Float(i/2)+sin(t*5)*6)
                let y=112+(i%2==0 ? 66:72)*t
                let amount=gate(0,0.18,0.57,1,t)
                put(x,y,9*amount+2,0xff6d95,amount,2,0.23*side)
                put(x-1.7,y+1.8,1.92,0xffe0ea,amount,4)
            }
        case .eat:
            let bite=smooth(0.09,0.34,u)
            let visible=gate(0,0.09,0.32,0.48,u)
            let y=43+bite*(id == .ink ? 24:38)
            let r=13.4*visible
            let x=(id == .ink ? -4:0)+13*sin(a*1.4)*(1-bite)
            if id == .peach {
                put(x,y,r*1.19,0xab3559,visible,2,0.08)
                put(x,y,r,0xff749b,visible,2,0.08)
                put(x-r*0.30,y+0.23*r,3.1,0xffebd9,visible,4)
                marks.append(Mark(x+2,y+0.69*r,2,6,0x7acc74,visible,4,-0.73))
            } else if id == .blue { ball(x,y,r,0xffb33b,visible,true) }
            else { ball(x,y,r,0x51e7ba,visible);put(x+2,y-1,r*0.51,0x18976e,visible,3) }
            for k in 0..<4 {
                let q=Float(k)*1.37
                let f=pulse(0.48+0.052*Float(k),0.115,u)
                shine(x+cos(q)*27,y+6+sin(q)*14,6,secondary,f)
            }
        case .sleep,.yawn:
            for i in 0..<3 {
                let t=cycle(elapsed*0.432+Float(i)/3)
                let fade=gate(0,0.20,0.62,1,t)*smooth(0.05,0.77,elapsed)*(move == .sleep ? 1:f)
                let x=48+25*t+5*sin(turn*t)
                let y=102+68*t
                put(x,y,6.5+6*t,0x5a72c0,fade,7,0.16)
                put(x-0.8,y+0.8,5.9+5.4*t,0xfaf9ff,fade,7,0.16)
            }
        case .sneeze:
            for i in 0..<6 {
                let t=clamp((u-0.55-0.007*Float(i))/0.27)
                let q=Float(i)*0.31-0.8
                put(12+cos(q)*68*t,74+sin(q)*52*t,3.92,0x9bddff,gate(0,0.1,0.42,1,t),4)
            }
        case .work:
            for j in 0..<3 {
                let t=cycle(u*2-Float(j)/3)
                put(65+Float(j)*8,145,3.36,primary,f*(0.48+0.52*sin(turn*t)),4)
            }
        case .twirl,.float:
            for j in 0..<8 {
                let b=Float(j),angle=a*1.54+turn*b/8
                let depth:Float=sin(angle)<0 ? -200:200
                put(79*cos(angle),17+11*sin(angle)+p.jump*0.73,4+1.63*sin(angle),j%2==0 ? primary:secondary,f,1,a,depth)
            }
        case .clap:
            for s:Float in [-1,1] {shine(s*(44+p.hug*17),63,9,secondary,f*p.hug)}
        case .dance,.ensemble:
            for i in 0..<4 {
                let t=cycle(elapsed*0.54+Float(i)*0.25)
                let x:Float=i%2==0 ? -1:1
                let fade=gate(0,0.16,0.67,1,t)*f
                put(x*(67+19*sin(3.3*t)),74+111*t,10,i%2==0 ? primary:secondary,fade,8,0.28*x)
            }
        case .juggle:
            for i in 0..<2 {
                let t=3*a+Float(i)*Float.pi
                let x=79*sin(t)
                let y=65+126*abs(cos(t))
                let tint=i==0 ? primary:secondary
                ball(x,y,9.4,tint,f,i==1)
            }
        case .celebrate:
            burst(15,0.18,primary,6)
            for i in 0..<18 {
                let h=Float(i)
                let t=clamp((u-0.20-0.013*h)/0.55)
                let q=(h+0.4)*1.624
                let x=sin(q)*(28+72*t)
                let y=150+25*cos(q)+165*t-295*t*t
                let col=[primary,secondary,0xffdc4c,0x65e5b7,0xff8bb3][i%5]
                if t>0 && t<1 {marks.append(Mark(x,y,2.9,4.74,col,gate(0,0.15,0.53,1,t),9,q+5*t))}
            }
        case .charm:
            switch id {
            case .peach:
                let t=clamp((u-0.35)/0.60),h=gate(0,0.17,0.55,1,t)
                let x=47*sin(2.24*t),y=72+102*t
                put(x,y,17*h,0xcd3464,h,2,-0.24)
                put(x,y,15.5*h,0xff6e99,h,2,-0.24)
                put(x-4,y+4,3.46,0xfff3ed,h,4)
                burst(8,0.33,0xff88b2,5)
            case .blue:
                for ring in 0...1 {
                    for i in 0..<17 {
                        let q=Float(i)*turn/17+a*1.4+Float(ring)*2.79
                        let z:Float=sin(q)<0 ? -180:180
                        let x=82*cos(q), y=58+22*sin(q)+(ring==0 ? 0.35:-0.35)*x
                        let amt=f*(0.74+0.26*sin(q))
                        put(x,y,i%5==0 ? 6.31:2.86,ring==0 ? 0x5ce5ff:0xb49aff,amt,i%5==0 ? 1:9,q,z)
                    }
                }
            case .ink:
                let k=gate(0.23,0.4,0.78,0.98,u)
                let x:Float = -5
                for j in 0..<3 {
                    let r=28+Float(j)*8
                    put(x,48,r,0xffc754,k*0.73,10,a*0.2+Float(j)*0.20)
                }
                shine(x,48,22,0xffe984,k)
                burst(9,0.30,0xffd375,1)
            }
        case .flourish:
            if id == .peach {
                for i in 0..<19 {
                    let b=Float(i),t=cycle(u*1.18+b*0.168)
                    let x=sin(b*2.39)*88+8*cos(5*t+b)
                    let y=196-175*t
                    let fade=gate(0,0.08,0.8,1,t)*f
                    let radius=4.2+4*abs(sin(b*1.5))
                    put(x,y,radius,i%2==0 ? 0xff80a5:0xffc7d3,fade,5,b+5*t,i%3==0 ? 180:-180)
                    put(x,y,radius*0.30,0xffe781,fade,4)
                }
            } else if id == .blue {
                for i in 0..<23 {
                    let k=Float(i),t=cycle(u*2.9+k*0.072)
                    let q=t*turn+k*0.95
                    let x=cos(q)*(76+16*cos(3*t))
                    let y=19+t*178
                    put(x,y,i%4==0 ? 8:3.4,i%2==0 ? 0x6cdbff:0x8565fc,f,i%4==0 ? 1:9,q,sin(q)*180)
                }
            } else {
                for j in 0..<12 {
                    let q=Float(j)*0.85+a*1.14
                    let x=69*cos(q),y=10+0.31*p.jump+7*sin(q)
                    let small=Float(j%4)
                    marks.append(Mark(x,y,20+small,5+small,0xe8c98c,0.79*f,4,0,z:-169))
                    marks.append(Mark(x,y+3,18+small,5+small,0xffefc7,0.94*f,4,0,z:-168))
                    if j%2==0 {shine(88*cos(q),82+67*sin(q),8,0xffda76,f)}
                }
            }
        case .pass,.catchBall:
            if move == .catchBall {burst(6,0.38,primary,1)}
        }
        return marks
    }
}
