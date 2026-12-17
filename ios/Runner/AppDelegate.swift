import Flutter
import UIKit
import GoogleMaps
import FBSDKShareKit
import Photos

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GMSServices.provideAPIKey("AIzaSyBfuz7PO4w7p7iOHYnfw-SpqCFUTIQmFd8")
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let reg = engineBridge.pluginRegistry.registrar(forPlugin: "BaahyDirectShare") {
      let ch = FlutterMethodChannel(name: "baahy/direct_share", binaryMessenger: reg.messenger())
      ch.setMethodCallHandler { call, result in DirectShare.shared.handle(call, result: result) }
    }
  }
}

/// «بزنس مع باهي» direct sharing (Emad 2026-12-16): pictures straight into Facebook / Instagram instead of the
/// phone's share window. Every call answers false when it cannot (app missing, too many photos); Dart falls back.
final class DirectShare: NSObject, SharingDelegate {
  static let shared = DirectShare()
  private var appId: String { (Bundle.main.object(forInfoDictionaryKey: "FacebookAppID") as? String) ?? "" }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    let files = args["files"] as? [String] ?? []
    switch call.method {
    case "story": result(story(args["target"] as? String ?? "", file: files.first, text: args["text"] as? String))
    case "facebookPost": result(facebookPost(files))
    case "instagramPost": instagramPost(files.first, result: result)
    default: result(false)
    }
  }

  /// Meta «Sharing to Stories»: the story editor opens with this picture as its background.
  private func story(_ target: String, file: String?, text: String?) -> Bool {
    guard let file, let data = FileManager.default.contents(atPath: file), !appId.isEmpty else { return false }
    var item: [String: Any]
    let link: String
    switch target {
    case "instagram":
      link = "instagram-stories://share?source_application=\(appId)"
      item = ["com.instagram.sharedSticker.backgroundImage": data]
    case "facebook":
      link = "facebook-stories://share"
      item = ["com.facebook.sharedSticker.backgroundImage": data, "com.facebook.sharedSticker.appID": appId]
    default: return false
    }
    guard let url = URL(string: link), UIApplication.shared.canOpenURL(url) else { return false }
    // The copied text stays on the clipboard with the picture, so it can still be pasted (a link sticker).
    if let text, !text.isEmpty { item["public.utf8-plain-text"] = text }
    UIPasteboard.general.setItems([item], options: [.expirationDate: Date().addingTimeInterval(300)])
    UIApplication.shared.open(url)
    return true
  }

  /// Instagram's new-post screen with this picture already chosen (Emad 17 Dec): it is saved to Photos, then
  /// `instagram://library?LocalIdentifier=` opens it. Answers true once the picture is saved (if that link fails,
  /// Instagram opens at its home); false when nothing was saved, so Dart saves it and shows the manual steps.
  private func instagramPost(_ file: String?, result: @escaping FlutterResult) {
    guard let file, let image = UIImage(contentsOfFile: file),
          let home = URL(string: "instagram://app"), UIApplication.shared.canOpenURL(home) else { result(false); return }
    PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
      guard status == .authorized || status == .limited else { DispatchQueue.main.async { result(false) }; return }
      var id: String?
      PHPhotoLibrary.shared().performChanges({
        id = PHAssetChangeRequest.creationRequestForAsset(from: image).placeholderForCreatedAsset?.localIdentifier
      }) { ok, _ in
        DispatchQueue.main.async {
          guard ok else { result(false); return }
          guard let id, let enc = id.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
                let url = URL(string: "instagram://library?LocalIdentifier=\(enc)") else {
            UIApplication.shared.open(home); result(true); return
          }
          UIApplication.shared.open(url) { opened in
            if !opened { UIApplication.shared.open(home) }
            result(true)
          }
        }
      }
    }
  }

  /// Facebook's own post screen with the pictures (Meta share kit; at most 6 photos, needs the Facebook app).
  private func facebookPost(_ files: [String]) -> Bool {
    let photos = files.compactMap { UIImage(contentsOfFile: $0) }.map { SharePhoto(image: $0, isUserGenerated: true) }
    guard !photos.isEmpty, photos.count <= 6, let vc = Self.topController() else { return false }
    let content = SharePhotoContent()
    content.photos = photos
    let dialog = ShareDialog(viewController: vc, content: content, delegate: self)
    dialog.mode = .native
    guard dialog.canShow else { return false }
    do { try dialog.validate() } catch { return false }
    return dialog.show()
  }

  private static func topController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let window = scenes.flatMap { $0.windows }.first { $0.isKeyWindow } ?? scenes.first?.windows.first
    var vc = window?.rootViewController
    while let p = vc?.presentedViewController { vc = p }
    return vc
  }

  func sharer(_ sharer: Sharing, didCompleteWithResults results: [String: Any]) {}
  func sharer(_ sharer: Sharing, didFailWithError error: Error) {}
  func sharerDidCancel(_ sharer: Sharing) {}
}
