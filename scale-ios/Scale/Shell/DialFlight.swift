import SwiftUI
import UIKit

/// The hand-off when a fast is set (owner: "condense the sheet down to the button
/// but the dial itself should move seamlessly to become the one on the home page,
/// as they're the same thing").
///
/// The sheet zooms back into its button as usual, without its dial; meanwhile a
/// copy of the dial flies, above everything, from where it was on the sheet to its
/// place on Fast home, which shows its own dial again the moment the copy lands.
/// Frames are measured by UIKit in window space, the space the flight draws in.
@MainActor
@Observable
final class DialFlight {
    /// The sheet's timer (its whole body; the dial is inset in it).
    @ObservationIgnored weak var sourceView: UIView?
    /// Fast home's dial.
    @ObservationIgnored weak var targetView: UIView?

    private(set) var frame: CGRect = .zero
    private(set) var hours: Double = 0
    /// Fast home hides its dial while the copy is in the air.
    private(set) var isFlying = false

    @ObservationIgnored private var window: UIWindow?

    /// Starts the flight if both ends are on screen; returns whether it did.
    func launch(hours: Double) -> Bool {
        guard !isFlying,
              let source = sourceView, let target = targetView,
              let targetWindow = target.window, source.window != nil,
              let scene = targetWindow.windowScene
        else { return false }
        let body = source.convert(source.bounds, to: nil)
        let to = target.convert(target.bounds, to: nil)
        guard to.width > 0, targetWindow.bounds.intersects(to) else { return false }
        // The dial sits inset in the timer's body by `TimerBody.discInset`.
        let inset = min(body.width, body.height) * TimerBody.discInset
        let from = body.insetBy(dx: inset, dy: inset)

        self.hours = hours
        frame = from
        isFlying = true

        let window = UIWindow(windowScene: scene)
        window.windowLevel = .normal + 1
        window.backgroundColor = .clear
        window.isUserInteractionEnabled = false
        let host = UIHostingController(rootView: FlightLayer(flight: self))
        host.view.backgroundColor = .clear
        window.rootViewController = host
        window.isHidden = false
        self.window = window

        Task { @MainActor in
            // Let the copy draw once at the start before it moves.
            try? await Task.sleep(for: .milliseconds(16))
            withAnimation(.spring(duration: 0.6, bounce: 0.14)) {
                self.frame = to
            } completion: {
                self.land()
            }
        }
        return true
    }

    private func land() {
        isFlying = false
        window?.isHidden = true
        window = nil
    }
}

/// What the flight window draws: only the dial, at the flight's frame.
private struct FlightLayer: View {
    let flight: DialFlight

    var body: some View {
        TimerDisc(hours: flight.hours)
            .frame(width: flight.frame.width, height: flight.frame.height)
            .position(x: flight.frame.midX, y: flight.frame.midY)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }
}
