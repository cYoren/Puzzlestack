import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    // The app draws its own header, so the window title is hidden and the title
    // bar is transparent: one title, not two.
    self.titleVisibility = .hidden
    self.titlebarAppearsTransparent = true

    super.awakeFromNib()
  }
}
