import CaptainCloak
import SwiftUI
import UIKit

/// Single-screen demo: type a message, tap Start, and the screen's own pixels get the message
/// hidden inside them via `CaptainCloak.hide`. The overlay carrying those pixels sits on top of
/// the real UI but never intercepts touches — `Stop` (and everything else) keeps working exactly
/// as before.
struct ContentView: View {
    @State private var message = ""
    @State private var isRunning = false
    @State private var overlayImage: UIImage?
    @State private var errorMessage: String?

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                DemoContent(message: $message, isRunning: isRunning, errorMessage: errorMessage) {
                    toggle(size: proxy.size)
                }

                if let overlayImage {
                    Image(uiImage: overlayImage)
                        .resizable()
                        .allowsHitTesting(false)
                        .ignoresSafeArea()
                }
            }
        }
        .ignoresSafeArea()
    }

    private func toggle(size: CGSize) {
        guard !isRunning else {
            isRunning = false
            overlayImage = nil
            return
        }

        errorMessage = nil

        // Render the *post-start* look of the screen (rather than the current, pre-toggle one)
        // so the frozen overlay we're about to show matches what the live UI flips to right after.
        let renderer = ImageRenderer(
            content: DemoContent(message: .constant(message), isRunning: true, errorMessage: nil, onToggle: {})
                .frame(width: size.width, height: size.height)
        )
        renderer.scale = UIScreen.main.scale

        guard let cgImage = renderer.cgImage else {
            errorMessage = "Couldn't capture the screen to hide pixels in."
            return
        }

        do {
            let encoded = try CaptainCloak.hide(message, in: cgImage)
            overlayImage = UIImage(cgImage: encoded, scale: renderer.scale, orientation: .up)
            isRunning = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct DemoContent: View {
    @Binding var message: String
    var isRunning: Bool
    var errorMessage: String?
    var onToggle: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Text("CaptainCloak")
                .font(.title)
                .bold()
            Text("Hide a message in this screen's pixels.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            TextField("Message to hide", text: $message)
                .textFieldStyle(.roundedBorder)
                .disabled(isRunning)

            Button(isRunning ? "Stop" : "Start", action: onToggle)
                .buttonStyle(.borderedProminent)
                .disabled(!isRunning && message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }

            if isRunning {
                Text("Hidden pixels are live on this screen — imperceptible by design. Tapping still works normally.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground))
    }
}

#Preview {
    ContentView()
}
