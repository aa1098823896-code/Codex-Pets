#include <metal_stdlib>
using namespace metal;

struct Vertex { float4 position, normal, pigment; };
struct Fiber { float4 root, offset, normal, pigment; };
struct Bone { float4x4 m; float3x3 n; };
struct Frame {
    float4 origin;     // x and baseline in pixels, pixels per scene unit, time
    float4 viewport;   // NDC mul, action glow, cheek color
    float4 style;      // actor id, stroke multiplier, fur sway, lid openness
};
struct Raster {
    float4 position [[position]];
    float3 n;
    float3 pigment;
    float ao;
    float3 p;
    float3 local;
    uint surface [[flat]];
};
inline float4 project(float3 p, constant Frame &f) {
    return float4((f.origin.x + p.x*f.origin.z)*f.viewport.x-1.0f,
                   1.0f-(f.origin.y-p.y*f.origin.z)*f.viewport.y,
                   0.5f-p.z/880.f, 1);
}
inline float sphereOcclusion(float3 p,float3 n,float3 c,float r) {
    float3 d=c-p; float inv=rsqrt(dot(d,d)+.0001);
    float facing=saturate(dot(n,d)*inv*.8+.28);
    float dist=saturate(r*inv);
    return facing*dist*dist*dist*dist;
}
inline float contact(uint b,float3 p,float3 n,constant Bone *bones,constant Frame &f){
    if(f.style.x>1.5f || b==1 || b>7) return 1.f;
    float3 head=bones[1].m[3].xyz;
    float3 torso=bones[0].m[3].xyz;
    float shade=.32*sphereOcclusion(p,n,head,46.f);
    if(b==0) {
        float3 l=(bones[2].m*float4(0,-20,0,1)).xyz;
        float3 r=(bones[3].m*float4(0,-20,0,1)).xyz;
        shade+=.32*(sphereOcclusion(p,n,l,14.f)+sphereOcclusion(p,n,r,14.f));
        shade+=.12*(sphereOcclusion(p,n,bones[6].m[3].xyz,15.f)+sphereOcclusion(p,n,bones[7].m[3].xyz,15.f));
    } else {
        shade+=.34*sphereOcclusion(p,n,torso,27.f);
    }
    return 1.-min(.58f,shade);
}
vertex Raster modelVertex(uint id [[vertex_id]], device const Vertex *vs [[buffer(0)]],
                          constant Bone *bones [[buffer(1)]], constant Frame &f [[buffer(2)]]) {
    Vertex v=vs[id];
    uint b=uint(v.position.w);
    float3 p=(bones[b].m*float4(v.position.xyz,1)).xyz;
    Raster o;
    o.position=project(p,f);
    o.n=normalize(bones[b].n*v.normal.xyz);
    o.pigment=v.pigment.rgb;
    o.ao=v.pigment.a*contact(b,p,o.n,bones,f);
    o.p=p; o.local=v.position.xyz;
    o.surface=uint(v.normal.w);
    return o;
}
constant float3 key = float3(-0.469,0.709,0.526);
constant float3 fill = float3(0.808,0.249,0.533);
constant float3 sun = float3(-0.304,0.403,0.863);
inline float power4(float a) { float b=a*a; return b*b; }
inline float power8(float a) { return power4(a*a); }

inline float3 down(float3 c,float a) {
    return mix(c,1.-(1.-c)*(1.-c),a);
}
// Pigments are authored in display space. A warm key and cool sky preserve colored shadows.
inline float3 nap(float3 c,float3 n,float ao, float3 p, constant Frame &f) {
    float l=dot(n,key);
    float h=saturate(l*.54+.5);
    float bounce=saturate(dot(n,fill));
    float rim=power4(1.-saturate(n.z));
    float wrap=0.72+0.32*h + 0.067*bounce;
    float3 tint=mix(float3(.87,.84,.94),float3(1.035,1.01,1.), h);
    if(f.style.x<0.5) {
        tint=mix(float3(1.0,.79,.875),float3(1.02,1.,1.), h);
        wrap=0.855 + .147*h + .035*bounce;
        c=mix(c,float3(1,.57,.69),f.viewport.w*.28*max(0.f,1.-abs(p.y-109.)/23.));
    } else {
        tint=mix(float3(.79,.80,1.07),float3(.98,1.07,1.055), h);
    }
    float3 light=c*tint*wrap;
    light+=float3(.65,.81,1.)*(.035*h*h + .155*rim) + float3(.062,.054,.057)*power8(saturate(dot(n,sun)));
    light*=mix(float3(.23,.14,.29),float3(1.),ao);
    float back=saturate(-.6*n.x+.7*n.y-.48*n.z);
    light+=float3(.13,.13,.155)*back*back*ao;
    return min(light,float3(1.));
}
inline float3 softFinish(float3 c,float3 n,float ao,float gloss) {
    float l=saturate(dot(n,key)*.67+.38);
    float front=saturate(dot(n,fill));
    float edge=power4(1.-saturate(n.z));
    float spec=power8(saturate(dot(n,sun)));
    float3 ambient=mix(float3(.52,.52,.68),float3(1.09,1.045,.96), l);
    float3 a=c*(ambient+float3(.105,.134,.16)*front);
    a+=float3(.045,.050,.059)*spec + float3(.055,.079,.108)*edge;
    float3 bounce=float3(.085,.12,.14)*power4(saturate(dot(n, float3(.72,.645,-.26))));
    a+=gloss*(float3(.39,.348,.285)*power4(spec) + bounce+float3(.02,.06,.07)*front*front);
    a+=float3(.16,.105,.063)*power4(saturate(dot(n,float3(-.91,.381,.03))));
    return a*ao;
}
fragment half4 modelFragment(Raster i [[stage_in]],constant Frame &f [[buffer(2)]]) {
    float3 n=normalize(i.n);
    float3 c=i.pigment;
    float ao=saturate(i.ao);
    float3 a;
    if (i.surface==5) {
        a=nap(c,n,ao,i.p,f);
    } else if (i.surface==2) {
        float3 ref=reflect(float3(0,0,-1),n);
        float y=ref.y+.12*ref.x;
        float shine=power4(saturate(dot(n,sun)));
        float band=smoothstep(-.12,.12,y);
        float top=power4(saturate(1.-abs(y-.48)));
        float lower=power4(saturate(1.-abs(y+.52)));
        float light=.51+.45*band+.28*lower+.27*top;
        a=c*float3(light,light*(.82+.18*band),light*(.68+.32*band));
        a+=float3(.48,.55,.49)*(power4(shine)+.55*top+.21*lower);
        a+=float3(.59,.42,.17)*power4(1.-abs(n.z));
        a*=ao;
    } else if (i.surface==3) {
        // Curved varnish, very dark at the center, with a split studio reflection.
        float3 r=reflect(float3(0,0,-1),n);
        float k=saturate(dot(n,sun));
        float strip=smoothstep(.48,.91,r.y)*saturate(.55-.49*r.x);
        float edge=power4(1.-saturate(n.z));
        a=c*(.78+.46*saturate(n.y*.5+.5)) + float3(.16,.17,.22)*strip;
        a+=float3(.124,.146,.196)*edge;
        a+=float3(.4,.42,.46)*power8(power8(k));
        a*=ao;
    } else if (i.surface==4) {
        a=mix(c,float3(1.),.09+.32*f.viewport.z)*ao;
    } else if (i.surface==6) {
        a=c*(.8+.25*saturate(dot(n,key)))+.075*power8(saturate(dot(n,sun)));
        a*=ao;
    } else if (i.surface==7) {
        a=softFinish(c,n,ao,.26)+float3(.1,.08,.075)*power4(saturate(n.y));
    } else if (i.surface==9) {
        a=c;
    } else {
        a=softFinish(c,n,ao,i.surface==1?1.:0.);
    }
    return half4(half3(saturate(a)),1.h);
}

// Each individual strand has a persistent 3-D root and a tapered, view-facing tip.
// Coverage is multisampled. No per-frame randomness is used.
struct HairOut { float4 position [[position]]; half3 c; };
vertex HairOut hairVertex(uint id [[vertex_id]],device const Fiber *fibers [[buffer(0)]],
                          constant Bone *bones [[buffer(1)]],constant Frame &f [[buffer(2)]]) {
    Fiber v=fibers[id/3];
    uint b=uint(v.root.w);
    uint j=id%3;
    float3 p=(bones[b].m*float4(v.root.xyz,1)).xyz;
    float3 d=(bones[b].m*float4(v.offset.xyz,0)).xyz;
    float3 n=normalize(bones[b].n*v.normal.xyz);
    HairOut o;
    if (n.z < -.33f) {
        o.position=float4(3.,3.,2.,1.); o.c=0;return o;
    }
    float wiggle=sin(.23*v.root.x+.18*v.root.y+f.origin.w*3.8+v.normal.w*.45);
    d.xy+=float2(.23*wiggle,.07*wiggle)*f.style.z;
    float2 across=float2(-d.y,d.x)*rsqrt(.0001+dot(d.xy,d.xy));
    float w=max(v.offset.w*f.style.y, .27/f.origin.z);
    float3 q=p;
    if(j==2) { q+=d; } else { q.xy+=across*(j==0?w:-w); }
    o.position=project(q,f);
    float3 light=nap(v.pigment.xyz,n,v.pigment.w*contact(b,p,n,bones,f),p,f);
    float boost=j==2?1.063:.967;
    light=light*boost+(j==2?.011:0.);
    o.c=half3(saturate(light));return o;
}
fragment half4 hairFragment(HairOut i [[stage_in]]) { return half4(i.c,1.h); }
struct Mark { float4 xywh, color, aux; };
struct MarkOut { float4 position [[position]]; float2 uv; half4 color; float2 param; float2 snap; };
vertex MarkOut markVertex(uint id [[vertex_id]],device const Mark *marks [[buffer(0)]],constant Frame &f [[buffer(2)]]) {
    Mark m=marks[id/6]; uint k=id%6;
    float2 coord=float2((k==1||k==2||k==4)?1.:-1.,(k==2||k==4||k==5)?1.:-1.);
    float s=sin(m.aux.y),c=cos(m.aux.y);
    float2 d=coord*m.xywh.zw;
    float2 p=m.xywh.xy+float2(d.x*c-d.y*s,d.x*s+d.y*c);
    MarkOut o;o.position=project(float3(p,m.aux.z),f);
    o.uv=coord;o.color=half4(m.color);o.param=m.aux.xw;o.snap=f.style.w<0.f ? max(m.xywh.zw*.5f,1.f):float2(0);return o;
}
fragment half4 markFragment(MarkOut in [[stage_in]]) {
    float2 p=in.uv;
    int kind=int(in.param.x);
    bool pixel=in.snap.x>0 && kind!=0;
    if (pixel) p=round(p*in.snap)/in.snap;
    float r=length(p);
    float a=0;
    if (kind==0) {a=power4(max(0.f,1.f-dot(p,p)));}
    else if (kind==1) {
        float d=pow(abs(p.x),.64f)+pow(abs(p.y),.64f);
        a=1.-smoothstep(.84,1.,d);
    } else if (kind==2) {
        p*=1.2; p.y+=.16;
        p.y-=.52*sqrt(abs(p.x));
        a=1.-smoothstep(.71,.86,length(p));
    } else if(kind==3) { a=(1.-smoothstep(.89,1.,r))*smoothstep(.76,.88,r); }
    else if(kind==4) { a=1.-smoothstep(.82,1.,r); }
    else if(kind==5) {
        float d=r-(.74+.16*cos(atan2(p.y,p.x)*5.));
        a=1.-smoothstep(-.085,.05,d);
    }
    else if(kind==6) {
        float d=r-(.71+.22*cos((atan2(p.y,p.x)-1.57)*5.));
        a=1.-smoothstep(-.095,.042,d);
    } else if(kind==7) {
        float d=min(max(abs(abs(p.y)-.62)-.11,abs(p.x)-.58),max(abs(p.y-p.x*1.09)-.166,abs(p.y)-.65));
        a=1.-smoothstep(-.035,.07,d);
    } else if(kind==8) {
        float d=length((p-float2(-.27,-.49))*float2(.83,1.13))-.30;
        d=min(d,max(abs(p.x-.04)-.087,abs(p.y-.07)-.68));
        d=min(d,max(abs(p.y-.59+p.x*.36)-.14,abs(p.x-.32)-.31));
        a=1.-smoothstep(-.04,.052,d);
    } else if(kind==9) {
        a=1.-smoothstep(.84,.96,max(abs(p.y),abs(p.x)));
    } else if(kind==10) {
        a=1.-smoothstep(.022,.063,abs(max(abs(p.y),abs(p.x))-.91));
    }
    if (pixel) a=step(.45,a);
    half alpha=half(a)*in.color.a;
    return half4(in.color.rgb*alpha,alpha);
}

struct PixelOut {
    float4 position [[position]];
    float2 uv;
};
// A nearest-texel fetch from hand-painted integer clusters, independent of the
// toy surface shader. Root translations are driven by the display timestamp.
vertex PixelOut pixelVertex(uint j [[vertex_id]],constant float4 &motion [[buffer(0)]],
                            constant Frame &f [[buffer(2)]]) {
    float2 edge=float2(j==1||j==2||j==4,j==2||j==4||j==5);
    float2 p=float2(-129.,224.)+float2(256.,-256.)*edge;
    p.y-=78.f;
    float2 rotated=float2(motion.z*p.x-motion.w*p.y,motion.w*p.x+motion.z*p.y);
    rotated+=motion.xy+float2(0,78);
    PixelOut o;
    o.position=project(float3(rotated,0),f);
    o.uv=edge*128.f;
    return o;
}
fragment half4 pixelFragment(PixelOut i [[stage_in]],device const uchar4 *grid [[buffer(0)]]) {
    int2 k=clamp(int2(floor(i.uv)),int2(0),int2(127));
    uchar4 b=grid[k.y*128+k.x];
    if(b.a==0) discard_fragment();
    return half4(b.bgra)/255.h;
}

struct GardenOut {float4 position [[position]];float2 uv;};
vertex GardenOut gardenVertex(uint id [[vertex_id]]) {
    float2 uv=float2(id==1 ? 2:0,id==2 ? 2:0);
    GardenOut o;
    o.uv=uv;
    o.position=float4(uv.x*2-1,1-uv.y*2,0.96,1);
    return o;
}
fragment half4 gardenFragment(GardenOut i [[stage_in]],texture2d<half,access::read> atlas [[texture(0)]],
                              constant float &t [[buffer(0)]]) {
    float2 p=floor(i.uv*float2(384,216));
    float2 q=p;
    if (p.y>=148 && p.y<=157) {
        q.x+=round(2.3*sin(t*1.82+p.y*1.07+0.053*p.x));
    } else if(p.y>187) {
        q.x+=round(0.98*sin(t*2.75+p.x*0.064)*smoothstep(189.f,216.f,p.y));
    }
    half4 col=atlas.read(uint2(clamp(q,float2(0),float2(383,215))));
    if(p.y<91 && col.r>.93h && col.g>.875h && distance(p,float2(270,37))>18.) {
        float phase=sin(t*2.3+p.x*.245+p.y*.18);
        col.rgb*=half(.91+.18*phase);
    }
    // Fireflies rise in separate lanes, with a tiny square core and soft halo.
    float band=floor(p.x/32);
    float2 center=float2(16.+32.*band+8.*sin(1.07*t+band*6.72),
        163.-72.*fract(t*.082+band*.395));
    float glow=pow(.5+.5*sin(t*2.35+2.71*band),3.)*sin(3.14159265*fract(t*.082+band*.395));
    float d=distance(p,round(center));
    float amount=glow*(.30*max(0.,1.-d/6.)+.68*(1.-step(1.16,d)));
    col.rgb=mix(col.rgb,half3(1.,.98,.63),half(amount));
    return col;
}
