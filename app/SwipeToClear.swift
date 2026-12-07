import AppKit
import SwiftUI

/// Pull a view to the left to dismiss it, with a red trash can revealed behind.
/// Works with a two-finger trackpad swipe and with click-and-drag.
struct SwipeToClear: ViewModifier {
    let clear: () -> Void

    @State private var offset: CGFloat = 0  // zero or negative
    @State private var monitor: Any?
    private let threshold: CGFloat = 100

    func body(content: Content) -> some View {
        content
            .offset(x: offset)
            // Only as wide as the gap, so it never shows through the glass card.
            .background(alignment: .trailing) {
                RoundedRectangle(cornerRadius: 12)
                    .fill(.red)
                    .overlay {
                        Image(systemName: "trash.fill")
                            .font(.title3)
                            .foregroundStyle(.white)
                            // Grows once letting go would clear the card.
                            .scaleEffect(-offset >= threshold ? 1.25 : 1)
                            .animation(.snappy, value: -offset >= threshold)
                    }
                    .frame(width: max(-offset - 8, 0))
                    .clipped()
                    .opacity(offset < -8 ? 1 : 0)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 5)
                    .onChanged { offset = min($0.translation.width, 0) }
                    .onEnded { _ in release() }
            )
            .onHover { inside in
                if inside { watchTrackpad() } else if offset == 0 { stopWatching() }
            }
            .onDisappear(perform: stopWatching)
            .accessibilityAction(named: "Clear", clear)
    }

    private func release() {
        if -offset >= threshold {
            clear()
        } else {
            withAnimation(.snappy) { offset = 0 }
        }
    }

    // SwiftUI has no two-finger swipe gesture outside List, so read scroll events.
    private func watchTrackpad() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            guard event.hasPreciseScrollingDeltas else { return event }
            if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
                release()
            } else if event.phase.contains(.changed),
                      offset < 0 || abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) {
                // Follow the fingers whether or not "natural scrolling" is on.
                let dx = event.isDirectionInvertedFromDevice ? event.scrollingDeltaX : -event.scrollingDeltaX
                offset = min(offset + dx, 0)
            }
            return event
        }
    }

    private func stopWatching() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
