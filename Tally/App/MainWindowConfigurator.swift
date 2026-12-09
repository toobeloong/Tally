#if os(macOS)
import AppKit
import SwiftUI

/// 强制主窗口出现在当前活动 Space 并居中。
/// macOS 在从命令行或非前台方式启动时，常把窗口分配到其他 Mission Control 空间，
/// 表现为「进程存在、窗口已创建但用户看不到」。
struct MainWindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        scheduleConfiguration(for: view, attempts: 0)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    private func scheduleConfiguration(for view: NSView, attempts: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            if let window = view.window {
                Self.configure(window)
                return
            }
            guard attempts < 6 else { return }
            scheduleConfiguration(for: view, attempts: attempts + 1)
        }
    }

    static func configure(_ window: NSWindow) {
        window.collectionBehavior.insert(.moveToActiveSpace)
        window.center()
        window.makeKeyAndOrderFront(nil)
    }
}
#endif
