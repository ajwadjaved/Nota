import AppKit
import SwiftUI

/// Renders the real overlay card, with sample advice, to docs/*.png.
/// Run it through tools/screenshots.sh.
@main
@MainActor
struct Screenshot {
    static func main() throws {
        let samples = [
            ("card-terminal", ColorScheme.dark, Guidance(
                title: "Scheme 'Notta' was not found",
                source: "Ghostty · xcodebuild",
                steps: [
                    GuidanceStep(text: "The project has no scheme called 'Notta'", isDone: true),
                    GuidanceStep(text: "List the schemes with xcodebuild -list"),
                    GuidanceStep(text: "Build again with the scheme named Nota"),
                ]
            )),
            ("card-excel", ColorScheme.light, Guidance(
                title: "Fix the #REF! error in D14",
                source: "Microsoft Excel · Q3-Budget",
                steps: [
                    GuidanceStep(text: "D14 points at a cell that no longer exists", isDone: true),
                    GuidanceStep(text: "Repoint it at the renamed Costs range"),
                ]
            )),
        ]

        for (name, scheme, guidance) in samples {
            let model = OverlayModel()
            model.guidance = guidance
            let card = OverlayView(model: model, solidBackground: true)
                .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
                .padding(40)
                .background(scheme == .dark
                    ? Color(red: 0.07, green: 0.05, blue: 0.08)
                    : Color(red: 0.93, green: 0.89, blue: 0.91))
                .environment(\.colorScheme, scheme)

            let renderer = ImageRenderer(content: card)
            renderer.scale = 2
            guard let image = renderer.cgImage,
                  let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
            else { fatalError("Could not render \(name)") }
            try png.write(to: URL(fileURLWithPath: "docs/\(name).png"))
            print("Wrote docs/\(name).png")
        }
    }
}
