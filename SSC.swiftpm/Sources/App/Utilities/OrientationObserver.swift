import SwiftUI
@preconcurrency import Combine

@MainActor
final class OrientationObserver: ObservableObject {
    enum Orientation {
        case portrait
        case landscape
    }
    
    @Published var orientation: Orientation
    private var cancellable: AnyCancellable?
    
    init() {
        // Initial orientation from window scene
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
            let interfaceOrientation = windowScene.effectiveGeometry.interfaceOrientation
            orientation = interfaceOrientation.isLandscape ? .landscape : .portrait
        } else {
            orientation = .landscape // Default
        }
        
        // Listen only for device orientation changes (not keyboard)
        // Use debounce to avoid rapid updates on initial load
        cancellable = NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)
            .debounce(for: .milliseconds(100), scheduler: DispatchQueue.main)
            .sink { [weak self] notification in
                guard let self = self else { return }
                guard let device = notification.object as? UIDevice else { return }
                let deviceOrientation = device.orientation
                guard deviceOrientation.isValidInterfaceOrientation else { return }
                
                let newOrientation: Orientation = deviceOrientation.isLandscape ? .landscape : .portrait
                // Only update if actually changed
                guard newOrientation != self.orientation else { return }
                withAnimation(.easeInOut(duration: 0.3)) {
                    self.orientation = newOrientation
                }
            }
    }
    // AnyCancellable automatically cancels on deallocation, no deinit needed
}
