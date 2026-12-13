import AppKit
import Metal
import QuartzCore

@main
@MainActor
struct ThreeFriends {
    static func main() {
        let owner=Owner()
        do {
            // No windows, status items, preference writes or renderer in a second copy.
            guard let lease=try DesktopLease.acquire(showStudio:owner.shouldShowStudio,onReopen:{
                [weak owner] in owner?.reopen()
            }) else {
                owner.alreadyRunning()
                return
            }
            // 1.0.0 predates the lock. A user may have it open during an upgrade.
            // Check only that specific older bundle, never elect an owner by PID.
            if let old=legacyInstance() {
                if owner.shouldShowStudio {old.activate(options:.activateAllWindows)}
                owner.alreadyRunning()
                return
            }
            let app=NSApplication.shared
            app.setActivationPolicy(.accessory)
            app.delegate=owner
            withExtendedLifetime((owner,lease)) { app.run() }
        } catch {
            fputs("无法确认桌宠是否已经运行 · \(error)\n",stderr)
            if !owner.testing {
                let alert=NSAlert()
                alert.messageText="无法检查桌宠运行状态"
                alert.informativeText=error.localizedDescription
                alert.runModal()
            }
            exit(EX_CANTCREAT)
        }
    }
    private static func legacyInstance()->NSRunningApplication? {
        guard let identifier=Bundle.main.bundleIdentifier else {return nil}
        return NSRunningApplication.runningApplications(withBundleIdentifier:identifier).first { app in
            guard app.processIdentifier != getpid(),!app.isTerminated,
                  app.executableURL?.lastPathComponent == "ThreeFriends",let url=app.bundleURL else {return false}
            return Bundle(url:url)?.object(forInfoDictionaryKey:"CFBundleVersion") as? String == "1"
        }
    }
}
@MainActor
final class Owner:NSObject,NSApplicationDelegate {
    var nest:Nest?
    private let args=CommandLine.arguments
    private var reopenPending=false
    var testing:Bool {args.contains("--probe") || args.contains("--inspect")}
    var shouldShowStudio:Bool {!testing && !args.contains("--desktop")}
    func alreadyRunning() {
        if testing {
            fputs("三小只正在运行。请退出桌宠后再进行窗口测试。\n",stderr)
            exit(EX_TEMPFAIL)
        }
    }
    func reopen() {
        if let nest {nest.revealStudio()}
        else {reopenPending=true}
    }
    private func arg(_ key:String)->String? {
        if let i=args.firstIndex(of:key),i+1<args.count {return args[i+1]}
        return nil
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        let probe=arg("--probe")
        let studioTest=args.contains("--inspect")
        let test=testing
        do {
            let url=Bundle.main.url(forResource:"Render",withExtension:"metal") ?? URL(fileURLWithPath:"Sources/Render.metal")
            let engine=try Engine(shader:url)
            let model=Nest(engine,testing:test)
            if let skin=arg("--style").flatMap(Edition.init(rawValue:)) {model.edition=skin}
            if let factor=arg("--size").flatMap(Double.init) {model.resize(factor)}
            if test {model.passThrough = !studioTest}
            if !test {menus()}
            model.start()
            nest=model
            if let file=probe {
                model.profiling=true
                measure(model,file:file,duration:max(3,Double(arg("--duration") ?? "10") ?? 10))
            } else if reopenPending || !args.contains("--desktop") {
                model.revealStudio()
                if studioTest {
                    if let selected=arg("--select").flatMap(Int.init).flatMap(Friend.init(rawValue:)) {model.selected=selected}
                    if let limit=arg("--limit").flatMap(Double.init) {
                        DispatchQueue.main.asyncAfter(deadline:.now()+limit){NSApp.terminate(nil)}
                    }
                }
            }
        } catch {
            fputs("无法启动三小只 · \(error)\n",stderr)
            if !test {
                let alert=NSAlert()
                alert.messageText="无法启动图形引擎"
                alert.informativeText=String(describing:error);alert.runModal()
            }
            NSApp.terminate(nil)
        }
    }
    func menus() {
        let main=NSMenu(),base=NSMenuItem(),app=NSMenu()
        main.addItem(base);base.submenu=app
        app.addItem(MenuButton("宠物小屋",key:"1"){[weak self] in self?.nest?.openStudio()})
        app.addItem(MenuButton("关闭窗口",key:"w"){[weak self] in self?.nest?.studio?.close()})
        app.addItem(.separator())
        app.addItem(MenuButton("退出三小只",key:"q"){NSApp.terminate(nil)})
        let edit=NSMenuItem(),list=NSMenu(title:"编辑")
        main.addItem(edit);edit.submenu=list
        list.addItem(withTitle:"剪切",action:#selector(NSText.cut(_:)),keyEquivalent:"x")
        list.addItem(withTitle:"拷贝",action:#selector(NSText.copy(_:)),keyEquivalent:"c")
        list.addItem(withTitle:"粘贴",action:#selector(NSText.paste(_:)),keyEquivalent:"v")
        list.addItem(withTitle:"全选",action:#selector(NSText.selectAll(_:)),keyEquivalent:"a")
        NSApp.mainMenu=main
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {
        reopen();return false
    }
    func applicationWillTerminate(_ notification:Notification){nest?.shutdown()}
    func applicationDidChangeScreenParameters(_ notification:Notification){
        for pet in nest?.pets ?? [] {pet.refit()}
    }
    private func measure(_ n:Nest,file:String,duration:Double) {
        DispatchQueue.main.asyncAfter(deadline:.now()+1.05){
            for c in n.pets {c.view.stats.begin(c.view.maximum)}
            let before=CACurrentMediaTime()
            DispatchQueue.main.asyncAfter(deadline:.now()+duration) {
                let seconds=CACurrentMediaTime()-before
                var result=[String:Any]()
                result["edition"]=n.edition.rawValue
                result["duration_s"]=seconds;result["scale"]=n.size
                result["device"]=n.engine.device.name
                result["path"]="NSView.displayLink + CAMetalDrawable.presentedTime"
                result["screen_scale"]=NSScreen.main?.backingScaleFactor ?? 0
                result["visible_simultaneous"]=n.pets.filter{$0.visible}.count
                for c in n.pets { c.view.stats.active=false;result[c.id.slug]=c.view.stats.summary() }
                do {
                    let data=try JSONSerialization.data(withJSONObject:result,options:[.prettyPrinted,.sortedKeys])
                    try data.write(to:URL(fileURLWithPath:file),options:.atomic)
                    print(String(decoding:data,as:UTF8.self))
                }catch{fputs("写入测试报告失败 \(error)\n",stderr)}
                NSApp.terminate(nil)
            }
        }
    }
}
