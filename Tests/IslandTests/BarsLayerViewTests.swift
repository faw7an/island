import AppKit
import Testing
@testable import Island

@MainActor
struct BarsLayerViewTests {
    private func heights(_ view: BarsLayerView) -> [Double] { (view.layer?.sublayers ?? []).map { Double($0.frame.height) } }

    @Test func movesOnlyInAWindow() async throws {
        let view = BarsLayerView()
        var reads = 0
        view.levels = { reads += 1; return [1, 0, 0.5, 0] }
        view.motion = .moving
        try await Task.sleep(for: .milliseconds(200))
        #expect(reads == 0)
        #expect(heights(view) == [2.5, 2.5, 2.5, 2.5])

        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 50, height: 50), styleMask: [], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView?.addSubview(view)
        for _ in 0..<50 where reads == 0 { try await Task.sleep(for: .milliseconds(50)) }
        #expect(heights(view) == [18, 2.5, 10.25, 2.5])

        view.motion = .resting
        #expect(heights(view) == [2.5, 2.5, 2.5, 2.5])
        view.motion = .moving
        view.removeFromSuperview()
        let before = reads
        try await Task.sleep(for: .milliseconds(200))
        #expect(reads == before)
    }
}

struct CoverPictureTests {
    @Test func hugeCoversAreShrunkAndRubbishIsRefused() throws {
        let bitmap = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 2000, pixelsHigh: 1000, bitsPerSample: 8, samplesPerPixel: 3,
                                                   hasAlpha: false, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        let data = try #require(bitmap.representation(using: .jpeg, properties: [:]))
        let picture = try #require(CoverPicture.small(from: data))
        #expect(picture.width == 360 && picture.height == 180)
        #expect(CoverPicture.small(from: Data("not a picture".utf8)) == nil)
    }
}
