import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// Modo rendimiento: datos del teléfono para elegir el nivel; no salen de la app.
  private var deviceChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    StoryChannel.register(with: engineBridge.applicationRegistrar.messenger())
    setUpDeviceChannel(messenger: engineBridge.applicationRegistrar.messenger())
  }

  private func setUpDeviceChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "gt.com.acuedd.idcmusic/device", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "signals", let self = self else {
        result(FlutterMethodNotImplemented)
        return
      }
      let info = ProcessInfo.processInfo
      var signals = self.powerState()
      signals["totalMemMb"] = Int(info.physicalMemory / 1_048_576)
      signals["processors"] = info.processorCount
      result(signals)
    }
    deviceChannel = channel

    let center = NotificationCenter.default
    for name in [Notification.Name.NSProcessInfoPowerStateDidChange, ProcessInfo.thermalStateDidChangeNotification] {
      center.addObserver(self, selector: #selector(powerStateChanged), name: name, object: nil)
    }
  }

  /// Bajo consumo y temperatura: cambian con la app abierta.
  private func powerState() -> [String: Any] {
    let info = ProcessInfo.processInfo
    let thermal: String
    switch info.thermalState {
    case .fair: thermal = "fair"
    case .serious: thermal = "serious"
    case .critical: thermal = "critical"
    default: thermal = "nominal"
    }
    return ["lowPower": info.isLowPowerModeEnabled, "thermal": thermal]
  }

  /// El sistema avisa desde cualquier hilo; el canal solo admite el principal.
  @objc private func powerStateChanged() {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      self.deviceChannel?.invokeMethod("powerState", arguments: self.powerState())
    }
  }
}
