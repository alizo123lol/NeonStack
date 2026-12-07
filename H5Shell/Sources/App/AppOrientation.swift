import UIKit

final class OrientationController {
    static let shared = OrientationController()
    var mask: UIInterfaceOrientationMask = .allButUpsideDown

    func set(_ newMask: UIInterfaceOrientationMask) {
        mask = newMask
        if #available(iOS 16.0, *) {
            guard let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene }).first else { return }
            let prefs = UIWindowScene.GeometryPreferences.iOS(interfaceOrientations: newMask)
            scene.requestGeometryUpdate(prefs) { _ in }
            scene.keyWindow?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        } else {
            UIDevice.current.setValue(
                newMask == .portrait ? UIInterfaceOrientation.portrait.rawValue
                                     : UIInterfaceOrientation.landscapeRight.rawValue,
                forKey: "orientation")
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
