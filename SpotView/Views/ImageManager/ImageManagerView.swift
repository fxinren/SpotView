import SwiftUI
import CoreData
import AppKit

/// Configures the ImageManager window to be freely resizable with the spec minimum size.
private struct ImageManagerWindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                window.styleMask.insert(.resizable)
                window.minSize = NSSize(width: Constants.imageManagerMinWidth, height: Constants.imageManagerMinHeight)
                window.title = L("image_manager.title")
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

struct ImageManagerView: View {
    @StateObject private var viewModel = ImageManagerViewModel()

    var body: some View {
        HStack(spacing: 0) {
            CollectionColumnView(viewModel: viewModel, width: Constants.imageManagerLeftColumnWidth)

            Divider()

            ImageGridView(viewModel: viewModel)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()

            ImageSourceColumnView(viewModel: viewModel, width: Constants.imageManagerRightColumnWidth)
        }
        .frame(
            minWidth: Constants.imageManagerMinWidth,
            idealWidth: Constants.imageManagerWindowWidth,
            maxWidth: .infinity,
            minHeight: Constants.imageManagerMinHeight,
            idealHeight: Constants.imageManagerWindowHeight,
            maxHeight: .infinity
        )
        .navigationTitle(L("image_manager.title"))
        .background(ImageManagerWindowConfigurator())
        .background(
            ZStack {
                Button("") { viewModel.handleKeyPress(1) }.keyboardShortcut("1", modifiers: [])
                Button("") { viewModel.handleKeyPress(2) }.keyboardShortcut("2", modifiers: [])
                Button("") { viewModel.handleKeyPress(3) }.keyboardShortcut("3", modifiers: [])
                Button("") { viewModel.handleKeyPress(4) }.keyboardShortcut("4", modifiers: [])
                Button("") { viewModel.handleKeyPress(5) }.keyboardShortcut("5", modifiers: [])
                Button("") { viewModel.handleKeyPress(6) }.keyboardShortcut("6", modifiers: [])
                Button("") { viewModel.handleKeyPress(7) }.keyboardShortcut("7", modifiers: [])
                Button("") { viewModel.handleKeyPress(8) }.keyboardShortcut("8", modifiers: [])
                Button("") { viewModel.handleKeyPress(9) }.keyboardShortcut("9", modifiers: [])
            }
            .opacity(0)
        )
    }
}
