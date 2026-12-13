import Foundation
import Darwin

// This subprocess owns no windows and never touches production preferences.
@main @MainActor struct LaunchFixture {
    static func main() throws {
        let args=CommandLine.arguments
        let folder=URL(fileURLWithPath:args[1],isDirectory:true)
        let mode=args[2]
        let end=ProcessInfo.processInfo.systemUptime+20
        func mark(_ tag:String) {
            let url=folder.appendingPathComponent("\(getpid()).\(tag)")
            precondition(FileManager.default.createFile(atPath:url.path,contents:nil))
        }
        func exists(_ name:String)->Bool {
            FileManager.default.fileExists(atPath:folder.appendingPathComponent(name).path)
        }
        if mode=="race" {
            mark("ready")
            while !exists("go") && ProcessInfo.processInfo.systemUptime<end {usleep(2000)}
        }
        do {
            let lease=try DesktopLease.acquire(in:folder,showStudio:mode=="show") {
                mark("reopened")
            }
            guard let lease else {mark("joined");return}
            mark("primary")
            withExtendedLifetime(lease) {
                while !exists("stop") && ProcessInfo.processInfo.systemUptime<end {
                    RunLoop.main.run(until:Date().addingTimeInterval(0.010))
                }
            }
        } catch {
            if mode != "reject" {throw error}
            mark("rejected")
        }
    }
}
