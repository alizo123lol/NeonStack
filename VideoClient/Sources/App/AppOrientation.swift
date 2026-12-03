import UIKit

/// 方向控制：平时锁竖屏，播放页切横屏
final class OrientationController {
    static let shared = OrientationController()

    var mask: UIInterfaceOrientationMask = .portrait

    func set(_ newMask: UIInterfaceOrientationMask) {
        mask = newMask

        if #available(iOS 16.0, *) {
            guard let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first else { return }
            let prefs = UIWindowScene.GeometryPreferences.iOS(interfaceOrientations: newMask)
            scene.requestGeometryUpdate(prefs) { _ in }
            scene.keyWindow?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        } else {
            let value: Int
            switch newMask {
            case .landscape, .landscapeLeft: value = UIInterfaceOrientation.landscapeLeft.rawValue
            case .landscapeRight: value = UIInterfaceOrientation.landscapeRight.rawValue
            default: value = UIInterfaceOrientation.portrait.rawValue
            }
            UIDevice.current.setValue(value, forKey: "orientation")
            UIViewController.attemptRotationToDeviceOrientation()
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        OrientationController.shared.mask
    }
}
