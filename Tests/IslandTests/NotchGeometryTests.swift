import CoreGraphics
import Testing
@testable import Island

struct NotchGeometryTests {
    private let screen = CGRect(x: 100, y: 50, width: 1470, height: 956)

    @Test func screenWithoutNotch() {
        #expect(NotchGeometry(screenFrame: screen, safeTop: 0, leftArea: nil, rightArea: nil) == nil)
    }

    @Test func framesStayOnTheNotch() throws {
        let geometry = try #require(NotchGeometry(
            screenFrame: screen, safeTop: 32,
            leftArea: CGRect(x: 100, y: 974, width: 640, height: 32),
            rightArea: CGRect(x: 930, y: 974, width: 640, height: 32)))
        #expect(geometry.notch == CGRect(x: 740, y: 974, width: 190, height: 32))
        for presentation in [Presentation.hidden, .notch, .closed, .peek, .open] {
            let frame = geometry.frame(for: presentation)
            #expect(frame.midX == geometry.notch.midX)
            #expect(frame.maxY == screen.maxY)
        }
        // Hovering anywhere that opens the island must leave the pointer inside the open island.
        for presentation in [Presentation.notch, .closed, .peek] {
            let zone = geometry.hoverZone(for: presentation), open = geometry.hoverZone(for: .open)
            #expect(zone.minX >= open.minX && zone.maxX <= open.maxX)
        }
        #expect(geometry.frame(for: .closed).size == CGSize(width: 278, height: 32))
        #expect(geometry.frame(for: .peek).size == CGSize(width: 450, height: 32))
        #expect(geometry.frame(for: .open).size == CGSize(width: 360, height: 146))
    }
}
