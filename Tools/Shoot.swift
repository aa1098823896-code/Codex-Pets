import Foundation
import Metal
import CoreGraphics
@main struct Shoot {
 static func main() throws {
    let engine=try Engine(shader:URL(fileURLWithPath:"Sources/Render.metal"))
    let tex=engine.texture(1536,864),target=Target()
    for skin in Edition.allCases {
        let team=Friend.allCases.map {id -> (Friend,Pose,Stage) in
            if skin == .toy {engine.load(id)}
            return (id,Pose(),Stage(x:Float(308+id.rawValue*460),y:704,scale:2.5,edition:skin))
        }
        let b=engine.render(target:target,to:tex,actors:team,gardenTime:0)
        b.commit();b.waitUntilCompleted()
        if let e=b.error {throw e}
        try writePNG(imageFromTexture(tex),"QA/\(skin.short)合照.png")
    }
 }
}
