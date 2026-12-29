import Foundation
import Metal
import ImageIO
import UniformTypeIdentifiers
@main enum Compare {
 static func main() throws {
 let e=try Engine(shader:URL(fileURLWithPath:"Sources/Render.metal"))
 e.load(.ink)
 let tex=e.texture(576,268), target=Target()
 let file=URL(fileURLWithPath:"Build/Moheng.gif")
 let count=125
 let dest=CGImageDestinationCreateWithURL(file as CFURL,UTType.gif.identifier as CFString,count,nil)!
 CGImageDestinationSetProperties(dest,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
 for j in 0..<count {try autoreleasepool {
 let t=Float(j)/25
 let gaze=Point(0.9*sin(turn*t/1.92)*gate(0,0.35,1.52,1.96,t),0.25*pulse(0.6,0.45,t))
 let move:Move=t<1.76 ? .wave : t<2 ? .idle : t<3.85 ? .twirl : .idle
 let p=Motion.sample(.ink,move,move == .twirl ? t-2 : t,clock:t,gaze:gaze)
 let l=Stage(x:144,y:237,scale:1.17,edition:.pixel)
 let r=Stage(x:432,y:237,scale:1.17,edition:.toy)
 let c=e.render(target:target,to:tex,clear:MTLClearColorMake(0.918,0.937,0.98,1),actors:[(.ink,p,l),(.ink,p,r)])
 c.commit();c.waitUntilCompleted()
 if let error=c.error{throw error}
 let frame=imageFromTexture(tex)
 if [11,32,61,73,81,108].contains(j){try writePNG(frame,"Build/compare-\(j).png")}
 CGImageDestinationAddImage(dest,frame,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.04]] as CFDictionary)
 }}
 precondition(CGImageDestinationFinalize(dest))
 print("Frames:",CGImageSourceGetCount(CGImageSourceCreateWithURL(file as CFURL,nil)!))
 }}
