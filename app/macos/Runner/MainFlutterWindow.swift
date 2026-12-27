import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    var windowFrame = self.frame
    // Not larger than the screen between menu bar and Dock.
    if let visible = NSScreen.main?.visibleFrame {
      windowFrame.size.width = min(windowFrame.width, visible.width)
      windowFrame.origin.x = max(visible.minX, min(windowFrame.minX, visible.maxX - windowFrame.width))
      windowFrame.size.height = min(windowFrame.height, visible.height)
      windowFrame.origin.y = max(visible.minY, min(windowFrame.minY, visible.maxY - windowFrame.height))
    }
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.contentMinSize = NSSize(width: 340, height: 480)
    // Opens where and as large as it was left.
    self.setFrameAutosaveName("main")

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
