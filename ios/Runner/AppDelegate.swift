import ARKit
import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var arChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ArMeasure") {
      registrar.register(
        ArViewFactory(messenger: registrar.messenger()), withId: "app.artape/ar_view")
      let channel = FlutterMethodChannel(
        name: "app.artape/ar", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler(Self.handle)
      arChannel = channel
    }
  }

  private static func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "support":
      result(ARWorldTrackingConfiguration.isSupported ? "supported" : "unsupported")
    case "permission":
      result(permissionName())
    case "requestPermission":
      AVCaptureDevice.requestAccess(for: .video) { _ in
        DispatchQueue.main.async { result(permissionName()) }
      }
    case "openSettings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(nil)
    case "install":
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func permissionName() -> String {
    switch AVCaptureDevice.authorizationStatus(for: .video) {
    case .authorized: return "granted"
    case .notDetermined: return "undetermined"
    default: return "denied"
    }
  }
}

private final class ArViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?)
    -> FlutterPlatformView
  {
    ArMeasureView(frame: frame, id: viewId, messenger: messenger)
  }
}

/// Shows the camera and reports the surface point under the centre of the view.
/// Points and lines are drawn by Flutter from the matrix sent with each frame.
private final class ArMeasureView: NSObject, FlutterPlatformView, ARSessionDelegate {
  private let sceneView: ARSCNView
  private let channel: FlutterMethodChannel
  private var lastSent: TimeInterval = 0

  init(frame: CGRect, id: Int64, messenger: FlutterBinaryMessenger) {
    sceneView = ARSCNView(frame: frame)
    channel = FlutterMethodChannel(name: "app.artape/ar_view_\(id)", binaryMessenger: messenger)
    super.init()
    sceneView.isUserInteractionEnabled = false
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self, call.method == "snapshot" else {
        result(FlutterMethodNotImplemented)
        return
      }
      let image = self.sceneView.snapshot()
      DispatchQueue.global(qos: .userInitiated).async {
        let data = image.jpegData(compressionQuality: 0.9)
        DispatchQueue.main.async {
          result(data.map { FlutterStandardTypedData(bytes: $0) })
        }
      }
    }
    let configuration = ARWorldTrackingConfiguration()
    configuration.planeDetection = [.horizontal, .vertical]
    sceneView.session.delegate = self
    sceneView.session.run(configuration)
  }

  deinit {
    sceneView.session.pause()
    channel.setMethodCallHandler(nil)
  }

  func view() -> UIView { sceneView }

  func session(_ session: ARSession, didUpdate frame: ARFrame) {
    let size = sceneView.bounds.size
    // About 30 updates a second are enough for the overlay.
    guard size.width > 0, size.height > 0, frame.timestamp - lastSent >= 0.03 else { return }
    lastSent = frame.timestamp

    var tracking = false
    if case .normal = frame.camera.trackingState { tracking = true }
    let orientation = sceneView.window?.windowScene?.interfaceOrientation ?? .portrait
    let projection = frame.camera.projectionMatrix(
      for: orientation, viewportSize: size, zNear: 0.001, zFar: 100)
    let matrix = projection * frame.camera.viewMatrix(for: orientation)
    let columns = [matrix.columns.0, matrix.columns.1, matrix.columns.2, matrix.columns.3]
    var message: [String: Any] = [
      "tracking": tracking,
      "matrix": columns.flatMap { [Double($0.x), Double($0.y), Double($0.z), Double($0.w)] },
    ]
    let centre = CGPoint(x: size.width / 2, y: size.height / 2)
    if tracking, let hit = raycast(centre) {
      let position = hit.worldTransform.columns.3
      message["hit"] = [Double(position.x), Double(position.y), Double(position.z)]
    }
    channel.invokeMethod("frame", arguments: message)
  }

  private func raycast(_ point: CGPoint) -> ARRaycastResult? {
    for target: ARRaycastQuery.Target in [.existingPlaneGeometry, .estimatedPlane] {
      if let query = sceneView.raycastQuery(from: point, allowing: target, alignment: .any),
        let first = sceneView.session.raycast(query).first
      {
        return first
      }
    }
    return nil
  }

  func session(_ session: ARSession, didFailWithError error: Error) {
    channel.invokeMethod("error", arguments: error.localizedDescription)
  }
}
