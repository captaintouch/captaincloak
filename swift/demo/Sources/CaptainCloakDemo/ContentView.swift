import AppKit
import CaptainCloak
import SwiftUI

/// Fixed window size, shared by the app's window and by the snapshot we render for encoding —
/// those two must stay in sync, or the overlay ends up misaligned with (or cropped from) the
/// actual window.
let demoWindowSize = CGSize(width: 480, height: 320)

/// Single-screen demo: type a message, hit Start, and the window's own pixels get the message
/// hidden inside them via `CaptainCloak.hide`. The overlay carrying those pixels sits on top of
/// the real UI but never intercepts touches/clicks — `Stop` (and everything else) keeps working
/// exactly as before.
struct ContentView: View {
    @State private var message = ""
    @State private var isRunning = false
    @State private var overlayImage: NSImage?
    @State private var errorMessage: String?

    var body: some View {
        ZStack {
            DemoContent(message: $message, isRunning: isRunning, errorMessage: errorMessage, onToggle: toggle)

            if let overlayImage {
                Image(nsImage: overlayImage)
                    .resizable()
                    .allowsHitTesting(false)
                    .ignoresSafeArea()
            }
        }
        .frame(width: demoWindowSize.width, height: demoWindowSize.height)
    }

    private func toggle() {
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
                .frame(width: demoWindowSize.width, height: demoWindowSize.height)
        )
        renderer.scale = NSScreen.main?.backingScaleFactor ?? 2

        guard let cgImage = renderer.cgImage else {
            errorMessage = "Couldn't capture the window to hide pixels in."
            return
        }

        do {
            let encoded = try CaptainCloak.hide(message, in: cgImage)
            overlayImage = NSImage(cgImage: encoded, size: NSSize(width: cgImage.width, height: cgImage.height))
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
            Text("Hide a message in this window's pixels.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            TextField("Message to hide", text: $message)
                .textFieldStyle(.roundedBorder)
                .disabled(isRunning)

            Button(isRunning ? "Stop" : "Start", action: onToggle)
                .keyboardShortcut(.defaultAction)
                .disabled(!isRunning && message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            if isRunning {
                Text("Hidden pixels are live on this window — imperceptible by design. Tapping still works normally.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

#Preview {
    ContentView()
}
