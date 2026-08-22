import AppKit
import SwiftUI

/// Bounded prompt field with a **legacy, always-visible** vertical scroller.
/// SwiftUI `TextField(axis: .vertical)` clips overflow on macOS; Keep’s chat
/// composer uses `NSScrollView` for the same reason.
struct ForgeScrollablePromptField: View {
    @Binding var text: String
    var placeholder: String
    var minHeight: CGFloat = 88
    var maxHeight: CGFloat = 160
    var isEditable: Bool = true

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForgePromptEditor(text: $text, isEditable: isEditable)
            if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(placeholder)
                    .font(.ps(13))
                    .foregroundStyle(PrismTheme.textTertiary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .allowsHitTesting(false)
            }
        }
        .frame(minHeight: minHeight, maxHeight: maxHeight)
        .frame(maxHeight: maxHeight)
        .padding(2)
        .background(PrismTheme.surfaceMuted.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityLabel(placeholder)
    }
}

struct ForgePromptEditor: NSViewRepresentable {
    @Binding var text: String
    var isEditable: Bool = true

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.backgroundColor = .clear
        scroll.contentView.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = false
        scroll.scrollerStyle = .legacy
        scroll.borderType = .noBorder
        scroll.autohidesScrollers = false

        let tv = NSTextView()
        tv.delegate = context.coordinator
        tv.isRichText = false
        tv.drawsBackground = false
        tv.backgroundColor = .clear
        tv.isEditable = isEditable
        tv.isSelectable = true
        tv.allowsUndo = true
        tv.font = NSFont.systemFont(ofSize: 13)
        tv.textColor = .labelColor
        tv.insertionPointColor = .prismAccentCaret
        tv.selectedTextAttributes = [
            .backgroundColor: NSColor.labelColor.withAlphaComponent(0.18)
        ]
        tv.textContainerInset = NSSize(width: 8, height: 8)
        tv.textContainer?.lineFragmentPadding = 4
        tv.minSize = NSSize(width: 0, height: 0)
        tv.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        tv.autoresizingMask = [.width]
        tv.textContainer?.widthTracksTextView = true
        tv.textContainer?.containerSize = NSSize(
            width: CGFloat.greatestFiniteMagnitude,
            height: CGFloat.greatestFiniteMagnitude
        )
        tv.string = text

        scroll.documentView = tv
        context.coordinator.textView = tv
        return scroll
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let tv = scrollView.documentView as? NSTextView else { return }
        context.coordinator.parent = self
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = false
        scrollView.scrollerStyle = .legacy
        tv.isEditable = isEditable
        tv.font = NSFont.systemFont(ofSize: 13)
        tv.textColor = .labelColor
        if tv.string != text {
            tv.string = text
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: ForgePromptEditor
        weak var textView: NSTextView?

        init(_ parent: ForgePromptEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let tv = textView else { return }
            parent.text = tv.string
        }
    }
}
