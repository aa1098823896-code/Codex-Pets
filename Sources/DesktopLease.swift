import Foundation
import Darwin

/// A desktop belongs to one process per account, regardless of which copy of
/// the app was opened. The kernel drops the lock even on a crash. Keep the
/// empty file: unlinking it while another process is opening it splits the lock.
final class DesktopLease {
    private let descriptor:Int32
    private let observer:NSObjectProtocol
    private static let reopen=Notification.Name("local.sanxiaozhi.desk.showStudio")
    private init(_ descriptor:Int32,_ observer:NSObjectProtocol) {
        self.descriptor=descriptor
        self.observer=observer
    }
    deinit {
        DistributedNotificationCenter.default().removeObserver(observer)
        Darwin.close(descriptor)
    }

    /// Returns nil after handing a normal launch to the current owner.
    /// Subscribe first so a second launch during graphics startup is not lost.
    @MainActor static func acquire(in directory:URL?=nil, showStudio:Bool,
                                   onReopen:@escaping @MainActor ()->Void) throws -> DesktopLease? {
        let fm=FileManager.default
        let folder=try directory ?? fm.url(for:.applicationSupportDirectory,in:.userDomainMask,
                                           appropriateFor:nil,create:true)
            .appendingPathComponent("local.sanxiaozhi.desk",isDirectory:true)
        try fm.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        let file=folder.appendingPathComponent("desktop.lock")
        let fd=Darwin.open(file.path,O_CREAT|O_RDWR|O_CLOEXEC|O_NOFOLLOW|O_NONBLOCK,0o600)
        guard fd>=0 else {throw POSIXError(POSIXErrorCode(rawValue:errno) ?? .EIO)}
        var info=stat()
        guard fstat(fd,&info)==0, info.st_uid==geteuid(), (info.st_mode & S_IFMT)==S_IFREG, info.st_nlink==1 else {
            Darwin.close(fd)
            throw POSIXError(.EACCES)
        }
        let center=DistributedNotificationCenter.default()
        let channel="\(geteuid()).\(folder.lastPathComponent)"
        let listener=center.addObserver(forName:reopen,object:channel,queue:.main) { _ in
            MainActor.assumeIsolated {onReopen()}
        }
        while flock(fd,LOCK_EX|LOCK_NB) != 0 {
            let code=errno
            if code==EINTR {continue}
            center.removeObserver(listener)
            Darwin.close(fd)
            guard code==EWOULDBLOCK else {throw POSIXError(POSIXErrorCode(rawValue:code) ?? .EIO)}
            if showStudio {
                center.postNotificationName(reopen,object:channel,userInfo:nil,deliverImmediately:true)
            }
            return nil
        }
        return DesktopLease(fd,listener)
    }
}
