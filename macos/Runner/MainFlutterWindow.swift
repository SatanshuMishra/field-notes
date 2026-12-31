import AVFoundation
import Cocoa
import CoreAudio
import FlutterMacOS

private let minimumContentWidth: CGFloat = 720
private let minimumContentHeight: CGFloat = 600
private let openingWindowWidth: CGFloat = 1200
private let openingWindowHeight: CGFloat = 800

private let benchSizeKey = "BENCH_SIZE"
private let benchWindowKey = "BENCH_WINDOW"
private let benchFloatingWindow = "float"
private let benchLongestSide = 100000

private let titleBarHeight: CGFloat = 42
private let windowButtonsLeading: CGFloat = 16
private let windowChannelName = "field_notes/window"
private let notificationSettingsChannelName = "field_notes/notification_settings"
private let deviceStorageChannelName = "field_notes/device_storage"
private let cameraSettingsChannelName = "field_notes/camera_settings"
private let audioOutputChannelName = "field_notes/audio_output"
private let stayAwakeChannelName = "field_notes/stay_awake"
private let audioPeaksChannelName = "field_notes/audio_peaks"
private let audioPeaksReadFrames: AVAudioFrameCount = 65536
private let cameraPrivacySettingsURL =
  "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera"
private let soundSettingsURL = "x-apple.systempreferences:com.apple.preference.sound"
private let notificationSettingsURLPrefix =
  "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id="
private let openingPaper = NSColor(
  name: NSColor.Name("openingPaper"),
  dynamicProvider: { appearance in
    appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
      ? NSColor(srgbRed: 0x1C / 255.0, green: 0x19 / 255.0, blue: 0x19 / 255.0, alpha: 1)
      : NSColor(srgbRed: 0xEF / 255.0, green: 0xE2 / 255.0, blue: 0xCE / 255.0, alpha: 1)
  }
)

class MainFlutterWindow: NSWindow {
  private var spellCheckBridge: SpellCheckBridge?
  private var imagePasteboardBridge: ImagePasteboardBridge?
  private var fileDropBridge: FileDropBridge?
  private var sparkleUpdaterBridge: SparkleUpdaterBridge?
  private var liveAudioBridge: LiveAudioBridge?
  private var videoFramesBridge: VideoFramesBridge?
  private var stayAwakeActivity: NSObjectProtocol?
  private var appearanceObservation: NSKeyValueObservation?
  private var windowChannel: FlutterMethodChannel?
  private var windowButtonPitch: CGFloat = 0
  private var isLayingOutWindowButtons = false

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    flutterViewController.backgroundColor = openingPaper
    self.backgroundColor = openingPaper
    self.contentViewController = flutterViewController
    self.contentMinSize = NSSize(
      width: minimumContentWidth,
      height: minimumContentHeight
    )
    self.titleVisibility = .hidden
    self.titlebarAppearsTransparent = true
    self.styleMask.insert(.fullSizeContentView)
    self.collectionBehavior.insert(.fullScreenPrimary)
    self.setFrame(self.openingFrame(), display: true)
    self.applyBenchWindow(ProcessInfo.processInfo.environment)

    RegisterGeneratedPlugins(registry: flutterViewController)
    self.registerWindowChannel(flutterViewController.engine.binaryMessenger)
    self.registerNotificationSettingsChannel(flutterViewController.engine.binaryMessenger)
    self.registerDeviceStorageChannel(flutterViewController.engine.binaryMessenger)
    self.registerCameraSettingsChannel(flutterViewController.engine.binaryMessenger)
    self.registerAudioOutputChannel(flutterViewController.engine.binaryMessenger)
    self.registerStayAwakeChannel(flutterViewController.engine.binaryMessenger)
    self.registerAudioPeaksChannel(flutterViewController.engine.binaryMessenger)
    self.liveAudioBridge = LiveAudioBridge(messenger: flutterViewController.engine.binaryMessenger)
    self.videoFramesBridge = VideoFramesBridge(messenger: flutterViewController.engine.binaryMessenger)
    self.spellCheckBridge = SpellCheckBridge(messenger: flutterViewController.engine.binaryMessenger)
    self.imagePasteboardBridge = ImagePasteboardBridge(messenger: flutterViewController.engine.binaryMessenger)
    self.fileDropBridge = FileDropBridge(messenger: flutterViewController.engine.binaryMessenger, view: flutterViewController.view)
    self.sparkleUpdaterBridge = SparkleUpdaterBridge(messenger: flutterViewController.engine.binaryMessenger)
    self.observeWindowButtonLayout()

    super.awakeFromNib()
    self.layoutWindowButtons()
  }

  private func registerWindowChannel(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: windowChannelName,
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "startDrag":
        self?.startDrag()
        result(nil)
      case "titlebarDoubleClick":
        self?.performTitlebarDoubleClick()
        result(nil)
      case "setAppearance":
        NSApp.appearance = MainFlutterWindow.appearance(named: call.arguments as? String)
        result(nil)
      case "windowState":
        result(self?.windowStateValue())
      case "setFullScreen":
        guard let fullScreen = call.arguments as? Bool else {
          result(
            FlutterError(
              code: "bad_arguments",
              message: "setFullScreen expects a bool",
              details: nil
            )
          )
          return
        }
        self?.setFullScreen(fullScreen)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.windowChannel = channel
    for name in [NSWindow.didEnterFullScreenNotification, NSWindow.didExitFullScreenNotification] {
      NotificationCenter.default.addObserver(
        self,
        selector: #selector(self.fullScreenDidChange(_:)),
        name: name,
        object: self
      )
    }
  }

  private var isFullScreen: Bool {
    return self.styleMask.contains(.fullScreen)
  }

  private func windowStateValue() -> [String: Bool] {
    return [
      "maximized": self.isZoomed,
      "active": self.isKeyWindow,
      "fullScreen": self.isFullScreen,
    ]
  }

  private func setFullScreen(_ fullScreen: Bool) {
    guard fullScreen != self.isFullScreen else {
      return
    }
    self.toggleFullScreen(nil)
  }

  @objc private func fullScreenDidChange(_ notification: Notification) {
    self.windowChannel?.invokeMethod("stateChanged", arguments: self.windowStateValue())
  }

  private func registerNotificationSettingsChannel(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: notificationSettingsChannelName,
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "open":
        result(MainFlutterWindow.openNotificationSettings())
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func registerCameraSettingsChannel(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: cameraSettingsChannelName,
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "openCameraSettings":
        MainFlutterWindow.openCameraPrivacySettings()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func registerAudioOutputChannel(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: audioOutputChannelName,
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "defaultOutputName":
        result(MainFlutterWindow.defaultOutputName())
      case "listOutputs":
        result(MainFlutterWindow.listOutputs())
      case "openSoundSettings":
        MainFlutterWindow.openSoundSettings()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func registerStayAwakeChannel(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: stayAwakeChannelName,
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "hold":
        self?.holdStayAwakeActivity()
        result(nil)
      case "release":
        self?.releaseStayAwakeActivity()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func holdStayAwakeActivity() {
    guard self.stayAwakeActivity == nil else {
      return
    }
    self.stayAwakeActivity = ProcessInfo.processInfo.beginActivity(
      options: [.userInitiated, .idleDisplaySleepDisabled, .idleSystemSleepDisabled],
      reason: "Recording in Field Notes"
    )
  }

  private func releaseStayAwakeActivity() {
    guard let activity = self.stayAwakeActivity else {
      return
    }
    ProcessInfo.processInfo.endActivity(activity)
    self.stayAwakeActivity = nil
  }

  private func registerDeviceStorageChannel(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: deviceStorageChannelName,
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "freeBytes":
        guard let arguments = call.arguments as? [String: Any],
          let path = arguments["path"] as? String
        else {
          result(FlutterError(code: "bad_arguments", message: "A path is required", details: nil))
          return
        }
        DispatchQueue.global(qos: .utility).async {
          let free = MainFlutterWindow.freeBytes(near: path)
          DispatchQueue.main.async { result(free) }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func registerAudioPeaksChannel(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: audioPeaksChannelName,
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "windowRms":
        guard let arguments = call.arguments as? [String: Any],
          let path = arguments["path"] as? String,
          let windowMs = arguments["windowMs"] as? Int,
          windowMs > 0
        else {
          result(
            FlutterError(
              code: "bad_arguments",
              message: "A path and a window length are required",
              details: nil
            )
          )
          return
        }
        DispatchQueue.global(qos: .utility).async {
          let rms = MainFlutterWindow.windowRms(path: path, windowMs: windowMs)
          DispatchQueue.main.async {
            if let rms = rms {
              result(rms)
            } else {
              result(
                FlutterError(
                  code: "decode-failed",
                  message: "The recording could not be decoded.",
                  details: nil
                )
              )
            }
          }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func windowFrames(sampleRate: Double, windowMs: Int) -> Int? {
    guard sampleRate.isFinite, sampleRate > 0 else { return nil }
    let frames = (sampleRate * Double(windowMs) / 1000).rounded()
    guard frames.isFinite, frames >= -9223372036854775808.0, frames < 9223372036854775808.0 else {
      return nil
    }
    return max(1, Int(frames))
  }

  private static func windowRms(path: String, windowMs: Int) -> [Double]? {
    guard
      let file = try? AVAudioFile(
        forReading: URL(fileURLWithPath: path),
        commonFormat: .pcmFormatFloat32,
        interleaved: false
      )
    else {
      return nil
    }
    let format = file.processingFormat
    let channels = Int(format.channelCount)
    guard channels > 0,
      let windowFrames = windowFrames(sampleRate: format.sampleRate, windowMs: windowMs),
      let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: audioPeaksReadFrames)
    else {
      return nil
    }
    var values: [Double] = []
    var sum = 0.0
    var filled = 0
    while file.framePosition < file.length {
      do {
        try file.read(into: buffer)
      } catch {
        return nil
      }
      let frames = Int(buffer.frameLength)
      guard frames > 0 else {
        break
      }
      guard let samples = buffer.floatChannelData else {
        return nil
      }
      for frame in 0..<frames {
        var mono = 0.0
        for channel in 0..<channels {
          mono += Double(samples[channel][frame])
        }
        mono /= Double(channels)
        sum += mono * mono
        filled += 1
        if filled == windowFrames {
          values.append((sum / Double(filled)).squareRoot())
          sum = 0
          filled = 0
        }
      }
    }
    if filled > 0 {
      values.append((sum / Double(filled)).squareRoot())
    }
    return values
  }

  private static func freeBytes(near path: String) -> Any? {
    var url = URL(fileURLWithPath: path)
    while !FileManager.default.fileExists(atPath: url.path) && url.path != "/" {
      url.deleteLastPathComponent()
    }
    guard
      let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
      let free = values.volumeAvailableCapacityForImportantUsage
    else {
      return nil
    }
    return NSNumber(value: free)
  }

  private static func openNotificationSettings() -> Any? {
    let bundleIdentifier = Bundle.main.bundleIdentifier ?? ""
    guard let url = URL(string: notificationSettingsURLPrefix + bundleIdentifier),
      NSWorkspace.shared.open(url)
    else {
      return FlutterError(
        code: "unavailable",
        message: "System Settings did not open.",
        details: nil
      )
    }
    return nil
  }

  private static func openCameraPrivacySettings() {
    guard let url = URL(string: cameraPrivacySettingsURL) else {
      return
    }
    _ = NSWorkspace.shared.open(url)
  }

  private static func openSoundSettings() {
    guard let url = URL(string: soundSettingsURL) else {
      return
    }
    _ = NSWorkspace.shared.open(url)
  }

  private static func defaultOutputName() -> String? {
    var deviceID = AudioObjectID(kAudioObjectUnknown)
    var deviceSize = UInt32(MemoryLayout<AudioObjectID>.size)
    var deviceAddress = AudioObjectPropertyAddress(
      mSelector: kAudioHardwarePropertyDefaultOutputDevice,
      mScope: kAudioObjectPropertyScopeGlobal,
      mElement: kAudioObjectPropertyElementMain
    )
    let deviceStatus = AudioObjectGetPropertyData(
      AudioObjectID(kAudioObjectSystemObject),
      &deviceAddress,
      0,
      nil,
      &deviceSize,
      &deviceID
    )
    guard deviceStatus == noErr, deviceID != kAudioObjectUnknown else {
      return nil
    }
    return stringProperty(kAudioObjectPropertyName, of: deviceID)
  }

  private static func listOutputs() -> [[String: String]] {
    let system = AudioObjectID(kAudioObjectSystemObject)
    var devicesAddress = AudioObjectPropertyAddress(
      mSelector: kAudioHardwarePropertyDevices,
      mScope: kAudioObjectPropertyScopeGlobal,
      mElement: kAudioObjectPropertyElementMain
    )
    var devicesSize: UInt32 = 0
    let stride = MemoryLayout<AudioObjectID>.stride
    guard
      AudioObjectGetPropertyDataSize(system, &devicesAddress, 0, nil, &devicesSize) == noErr,
      Int(devicesSize) >= stride
    else {
      return []
    }
    var deviceIDs = [AudioObjectID](
      repeating: AudioObjectID(kAudioObjectUnknown),
      count: Int(devicesSize) / stride
    )
    guard
      AudioObjectGetPropertyData(system, &devicesAddress, 0, nil, &devicesSize, &deviceIDs)
        == noErr
    else {
      return []
    }
    return deviceIDs.prefix(Int(devicesSize) / stride).compactMap { outputEntry(for: $0) }
  }

  private static func outputEntry(for deviceID: AudioObjectID) -> [String: String]? {
    var streamsAddress = AudioObjectPropertyAddress(
      mSelector: kAudioDevicePropertyStreams,
      mScope: kAudioObjectPropertyScopeOutput,
      mElement: kAudioObjectPropertyElementMain
    )
    var streamsSize: UInt32 = 0
    guard
      AudioObjectGetPropertyDataSize(deviceID, &streamsAddress, 0, nil, &streamsSize) == noErr,
      streamsSize > 0,
      let uid = stringProperty(kAudioDevicePropertyDeviceUID, of: deviceID),
      let name = stringProperty(kAudioObjectPropertyName, of: deviceID)
    else {
      return nil
    }
    return ["id": uid, "name": name]
  }

  private static func stringProperty(
    _ selector: AudioObjectPropertySelector,
    of objectID: AudioObjectID
  ) -> String? {
    var value = "" as CFString
    var size = UInt32(MemoryLayout<CFString>.size)
    var address = AudioObjectPropertyAddress(
      mSelector: selector,
      mScope: kAudioObjectPropertyScopeGlobal,
      mElement: kAudioObjectPropertyElementMain
    )
    let status = withUnsafeMutablePointer(to: &value) { pointer in
      AudioObjectGetPropertyData(objectID, &address, 0, nil, &size, pointer)
    }
    guard status == noErr else {
      return nil
    }
    let text = value as String
    return text.isEmpty ? nil : text
  }

  private static func appearance(named id: String?) -> NSAppearance? {
    switch id {
    case "dark":
      return NSAppearance(named: .darkAqua)
    case "light":
      return NSAppearance(named: .aqua)
    default:
      return nil
    }
  }

  private func startDrag() {
    guard let event = NSApp.currentEvent,
      event.type == .leftMouseDown || event.type == .leftMouseDragged
    else {
      return
    }
    self.performDrag(with: event)
  }

  private func performTitlebarDoubleClick() {
    switch UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") {
    case "Minimize":
      self.performMiniaturize(nil)
    case "None":
      return
    default:
      self.performZoom(nil)
    }
  }

  private func observeWindowButtonLayout() {
    let names: [NSNotification.Name] = [
      NSWindow.didResizeNotification,
      NSWindow.didExitFullScreenNotification,
      NSWindow.didBecomeKeyNotification,
      NSWindow.didResignKeyNotification,
    ]
    for name in names {
      NotificationCenter.default.addObserver(
        self,
        selector: #selector(self.layoutWindowButtons),
        name: name,
        object: self
      )
    }
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(self.titlebarFrameDidChange(_:)),
      name: NSView.frameDidChangeNotification,
      object: nil
    )
    self.appearanceObservation = self.observe(\.effectiveAppearance) { window, _ in
      DispatchQueue.main.async {
        window.layoutWindowButtons()
      }
    }
  }

  @objc private func titlebarFrameDidChange(_ notification: Notification) {
    guard let view = notification.object as? NSView,
      view.window === self,
      let close = self.standardWindowButton(.closeButton),
      let miniaturize = self.standardWindowButton(.miniaturizeButton),
      let zoom = self.standardWindowButton(.zoomButton)
    else {
      return
    }
    let titlebarViews: [NSView?] = [
      close.superview?.superview,
      close.superview,
      close,
      miniaturize,
      zoom,
    ]
    guard titlebarViews.contains(where: { $0 === view }) else {
      return
    }
    self.layoutWindowButtons()
  }

  @objc private func layoutWindowButtons() {
    guard !self.isLayingOutWindowButtons,
      !self.styleMask.contains(.fullScreen),
      let close = self.standardWindowButton(.closeButton),
      let miniaturize = self.standardWindowButton(.miniaturizeButton),
      let zoom = self.standardWindowButton(.zoomButton),
      let container = close.superview?.superview
    else {
      return
    }
    let spacing = miniaturize.frame.minX - close.frame.minX
    if spacing > 0, spacing == zoom.frame.minX - miniaturize.frame.minX {
      self.windowButtonPitch = spacing
    }
    let pitch = self.windowButtonPitch > 0 ? self.windowButtonPitch : spacing
    guard pitch > 0 else {
      return
    }
    self.isLayingOutWindowButtons = true
    defer {
      self.isLayingOutWindowButtons = false
    }
    container.frame = NSRect(
      x: container.frame.minX,
      y: self.frame.height - titleBarHeight,
      width: container.frame.width,
      height: titleBarHeight
    )
    let buttonY = (titleBarHeight - close.frame.height) / 2
    for (index, button) in [close, miniaturize, zoom].enumerated() {
      button.setFrameOrigin(
        NSPoint(x: windowButtonsLeading + CGFloat(index) * pitch, y: buttonY)
      )
    }
  }

  private func applyBenchWindow(_ environment: [String: String]) {
    if let size = MainFlutterWindow.benchContentSize(environment[benchSizeKey]) {
      self.isRestorable = false
      self.setContentSize(size)
      self.center()
    }
    if environment[benchWindowKey] == benchFloatingWindow {
      self.level = .floating
      self.ignoresMouseEvents = true
    }
  }

  private static func benchContentSize(_ value: String?) -> NSSize? {
    guard let value = value else {
      return nil
    }
    let parts = value.split(separator: "x", omittingEmptySubsequences: false)
    guard parts.count == 2,
      let width = Int(parts[0]),
      let height = Int(parts[1]),
      (1...benchLongestSide).contains(width),
      (1...benchLongestSide).contains(height)
    else {
      return nil
    }
    return NSSize(width: CGFloat(width), height: CGFloat(height))
  }

  private func openingFrame() -> NSRect {
    let minimumFrame = self.frameRect(
      forContentRect: NSRect(origin: .zero, size: self.contentMinSize)
    )
    let visible = (self.screen ?? NSScreen.main)?.visibleFrame
      ?? NSRect(x: 0, y: 0, width: openingWindowWidth, height: openingWindowHeight)
    let width = max(min(openingWindowWidth, visible.width), minimumFrame.width)
    let height = max(min(openingWindowHeight, visible.height), minimumFrame.height)
    return NSRect(
      x: visible.midX - width / 2,
      y: visible.midY - height / 2,
      width: width,
      height: height
    )
  }
}
