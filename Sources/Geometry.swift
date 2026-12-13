import Foundation
import simd

typealias V = SIMD3<Float>
typealias F4 = SIMD4<Float>
typealias Mat = simd_float4x4
let identity = matrix_identity_float4x4
func T(_ p: V) -> Mat { var m = identity; m.columns.3 = F4(p,1); return m }
func S(_ s: V) -> Mat { Mat(diagonal:F4(s,1)) }
func RX(_ a: Float) -> Mat { Mat(simd_quatf(angle:a,axis:V(1,0,0))) }
func RY(_ a: Float) -> Mat { Mat(simd_quatf(angle:a,axis:V(0,1,0))) }
func RZ(_ a: Float) -> Mat { Mat(simd_quatf(angle:a,axis:V(0,0,1))) }
func pivot(_ p: V, _ m: Mat) -> Mat { T(p) * m * T(-p) }
func rgb(_ n: Int) -> V { V(Float((n>>16)&255),Float((n>>8)&255),Float(n&255))/255 }
func clamp(_ x: Float, _ low: Float = 0, _ high: Float = 1) -> Float { min(high, max(low, x)) }
func lerp(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b-a)*t }
func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float { let u = clamp((x-a)/(b-a)); return u*u*(3-2*u) }
extension F4 { var xyz: V { V(x,y,z) } }
extension Mat {
    func point(_ p: V) -> V { (self * F4(p,1)).xyz }
    func direction(_ v: V) -> V { (self * F4(v,0)).xyz }
}
enum Surface: Int {
    case matte = 0, enamel, gold, glass, glow, velvet, thread, satin, shadow, sparkle
}
// Authored colors are sRGB. AO is a per-vertex ambient visibility in 0...1.
struct Vertex {
    var position, normal, pigment: F4
    init(_ p: V, _ n: V, _ c: V, _ bone: Int, _ finish: Surface = .matte, _ ao: Float = 1) {
        position = F4(p,Float(bone)); normal = F4(n,Float(finish.rawValue)); pigment = F4(c,ao)
    }
}
struct Mesh {
    var vertices = [Vertex]()
    var indices = [UInt32]()
    mutating func tri(_ i: Int, _ j: Int, _ k: Int) { indices.append(UInt32(i)); indices.append(UInt32(j)); indices.append(UInt32(k)) }
    mutating func quad(_ i: Int, _ j: Int, _ k: Int, _ l: Int) { tri(i,j,k); tri(i,k,l) }
}
enum Friend: Int, CaseIterable, Codable {
    case peach, blue, ink
    var name: String { ["桃桃云","蓝绒结","墨衡"][rawValue] }
    var slug: String { ["taotaoyun","lanrongjie","moheng"][rawValue] }
}
// Normalized motion tracks. Mirroring is done by yaw, never by flipping the face.
struct Pose {
    var time: Float = 0             // seconds
    var lookX: Float = 0            // -1 screen left ... 1 right
    var lookY: Float = 0            // -1 down ... 1 up
    var blink: Float = 0            // 1 completely closed
    var breath: Float = 0           // -1 ... 1
    var tilt: Float = 0             // head roll in radians
    var nod: Float = 0              // head pitch in radians, positive down
    var lean: Float = 0             // body roll in radians
    var smile: Float = 0            // -1 ... 1
    var blush: Float = 0
    var mouth: Float = 0            // opening 0 ... 1
    var crouch: Float = 0           // 0...1
    var stretch: Float = 0          // -1 ... 1
    var jump: Float = 0             // lift in WORLD UNITS; root applied by renderer
    var airborne: Float = 0         // 0...1
    var run: Float = 0              // signed locomotion, -1 left ... 1 right
    var stride: Float = 0           // radians
    var left: Float = 0             // raise screen-left arm 0...1
    var right: Float = 0            // raise screen-right arm 0...1
    var open: Float = 0             // spread arms 0...1
    var hug: Float = 0              // reach both paws together 0...1
    var wave: Float = 0             // oscillation -1 ... 1
    var sit: Float = 0              // 0...1
    var sleep: Float = 0            // 0...1
    var wiggle: Float = 0           // secondary tail/ear action -1 ... 1
    var spin: Float = 0             // y axis radians, applied by renderer
    var roll: Float = 0             // z axis radians, applied by renderer
    var sway: Float = 0             // horizontal units, applied by renderer
    var power: Float = 0            // glow / flourish 0...1
}
func blend(_ a:V,_ b:V,_ x:Float)->V { a + (b-a)*x }
