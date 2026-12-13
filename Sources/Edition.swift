import Foundation
import simd

enum Edition:String,CaseIterable,Codable {
    case pixel, toy
    var name:String { self == .pixel ? "像素艺术":"立体手办" }
    var short:String { self == .pixel ? "像素":"立体" }
}

func renderSprite(_ grid:PixelGrid, id:Friend, pose:Pose, yaw:Float=0, elevation:Float=0) {
    grid.clear()
    let angle=yaw+pose.spin
    if id == .ink {
        drawPixelInk(grid,pose,yaw:angle,elevation:elevation)
    } else {
        drawPixelCloud(grid,id,pose,yaw:angle,elevation:elevation)
    }
}
