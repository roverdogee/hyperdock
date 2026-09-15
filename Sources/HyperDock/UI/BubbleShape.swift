import SwiftUI

/// Which edge the Dock sits on, and therefore which way the bubble's pointer aims.
enum DockEdge: Sendable {
    case bottom, left, right

    var isHorizontal: Bool { self == .bottom }
}

/// The preview bubble outline: a rounded rectangle with a triangular pointer aimed at
/// the Dock icon that opened it.
///
/// This is a single `Shape` rather than a rectangle with a separate triangle view so
/// that the Liquid Glass material, the border and the shadow all follow one continuous
/// path. `glassEffect(_:in:)` renders correctly along an arbitrary shape, and a shadow
/// cast from two overlapping views would show a seam where they meet.
nonisolated struct BubbleShape: InsettableShape, Sendable {
    /// Where the pointer meets the body, in the shape's own coordinate space. Tracks
    /// the Dock icon, which moves as the Dock magnifies or slides in.
    var pointerPosition: CGFloat
    var edge: DockEdge
    var cornerRadius: CGFloat = 12
    var pointerWidth: CGFloat = 22
    var pointerLength: CGFloat = 10
    /// Liquid Glass looks more natural when the pointer flows out of the body instead
    /// of ending in the original theme's sharp triangular shoulders.
    var smoothPointer: Bool = false
    var insetAmount: CGFloat = 0
    /// Lets the pointer animate along the edge when the user slides to a neighbouring
    /// icon instead of the whole bubble jumping.
    var showsPointer: Bool = true

    var animatableData: CGFloat {
        get { pointerPosition }
        set { pointerPosition = newValue }
    }

    nonisolated func inset(by amount: CGFloat) -> BubbleShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    nonisolated func path(in rect: CGRect) -> Path {
        let rect = rect.insetBy(dx: insetAmount, dy: insetAmount)
        guard rect.width > 0, rect.height > 0 else { return Path() }
        guard showsPointer else {
            return Path(roundedRect: rect, cornerRadius: cornerRadius)
        }

        // Reserve the pointer's depth out of the body so the overall shape still fits
        // the frame it was given.
        let body: CGRect
        switch edge {
        case .bottom: body = CGRect(x: rect.minX, y: rect.minY,
                                    width: rect.width, height: rect.height - pointerLength)
        case .left:   body = CGRect(x: rect.minX + pointerLength, y: rect.minY,
                                    width: rect.width - pointerLength, height: rect.height)
        case .right:  body = CGRect(x: rect.minX, y: rect.minY,
                                    width: rect.width - pointerLength, height: rect.height)
        }

        // Keep the pointer clear of the rounded corners, or it grows a visible notch.
        let inset = cornerRadius + pointerWidth / 2
        let half = pointerWidth / 2

        if smoothPointer {
            return continuousPath(body: body, inset: inset, half: half)
        }

        var path = Path(roundedRect: body, cornerRadius: cornerRadius)

        switch edge {
        case .bottom:
            let x = min(max(pointerPosition, body.minX + inset), body.maxX - inset)
            path.move(to: CGPoint(x: x - half, y: body.maxY))
            path.addLine(to: CGPoint(x: x, y: body.maxY + pointerLength))
            path.addLine(to: CGPoint(x: x + half, y: body.maxY))
            path.closeSubpath()

        case .left:
            let y = min(max(pointerPosition, body.minY + inset), body.maxY - inset)
            path.move(to: CGPoint(x: body.minX, y: y - half))
            path.addLine(to: CGPoint(x: body.minX - pointerLength, y: y))
            path.addLine(to: CGPoint(x: body.minX, y: y + half))
            path.closeSubpath()

        case .right:
            let y = min(max(pointerPosition, body.minY + inset), body.maxY - inset)
            path.move(to: CGPoint(x: body.maxX, y: y - half))
            path.addLine(to: CGPoint(x: body.maxX + pointerLength, y: y))
            path.addLine(to: CGPoint(x: body.maxX, y: y + half))
            path.closeSubpath()
        }

        return path
    }

    /// A single outline for Liquid Glass. Separate rounded-rectangle and pointer
    /// subpaths look like one filled shape, but the glass compositor refracts both edges
    /// and produces the wide double-lobed tail seen in earlier builds.
    private nonisolated func continuousPath(body: CGRect, inset: CGFloat,
                                             half: CGFloat) -> Path {
        let radius = min(cornerRadius, min(body.width, body.height) / 2)
        var path = Path()

        switch edge {
        case .bottom:
            let x = min(max(pointerPosition, body.minX + inset), body.maxX - inset)
            path.move(to: CGPoint(x: body.minX + radius, y: body.minY))
            path.addLine(to: CGPoint(x: body.maxX - radius, y: body.minY))
            path.addQuadCurve(to: CGPoint(x: body.maxX, y: body.minY + radius),
                              control: CGPoint(x: body.maxX, y: body.minY))
            path.addLine(to: CGPoint(x: body.maxX, y: body.maxY - radius))
            path.addQuadCurve(to: CGPoint(x: body.maxX - radius, y: body.maxY),
                              control: CGPoint(x: body.maxX, y: body.maxY))
            path.addLine(to: CGPoint(x: x + half, y: body.maxY))
            path.addCurve(to: CGPoint(x: x, y: body.maxY + pointerLength),
                          control1: CGPoint(x: x + half * 0.45, y: body.maxY),
                          control2: CGPoint(x: x + 2, y: body.maxY + pointerLength - 1))
            path.addCurve(to: CGPoint(x: x - half, y: body.maxY),
                          control1: CGPoint(x: x - 2, y: body.maxY + pointerLength - 1),
                          control2: CGPoint(x: x - half * 0.45, y: body.maxY))
            path.addLine(to: CGPoint(x: body.minX + radius, y: body.maxY))
            path.addQuadCurve(to: CGPoint(x: body.minX, y: body.maxY - radius),
                              control: CGPoint(x: body.minX, y: body.maxY))
            path.addLine(to: CGPoint(x: body.minX, y: body.minY + radius))
            path.addQuadCurve(to: CGPoint(x: body.minX + radius, y: body.minY),
                              control: CGPoint(x: body.minX, y: body.minY))

        case .left:
            let y = min(max(pointerPosition, body.minY + inset), body.maxY - inset)
            path.move(to: CGPoint(x: body.minX + radius, y: body.minY))
            path.addLine(to: CGPoint(x: body.maxX - radius, y: body.minY))
            path.addQuadCurve(to: CGPoint(x: body.maxX, y: body.minY + radius),
                              control: CGPoint(x: body.maxX, y: body.minY))
            path.addLine(to: CGPoint(x: body.maxX, y: body.maxY - radius))
            path.addQuadCurve(to: CGPoint(x: body.maxX - radius, y: body.maxY),
                              control: CGPoint(x: body.maxX, y: body.maxY))
            path.addLine(to: CGPoint(x: body.minX + radius, y: body.maxY))
            path.addQuadCurve(to: CGPoint(x: body.minX, y: body.maxY - radius),
                              control: CGPoint(x: body.minX, y: body.maxY))
            path.addLine(to: CGPoint(x: body.minX, y: y + half))
            path.addCurve(to: CGPoint(x: body.minX - pointerLength, y: y),
                          control1: CGPoint(x: body.minX, y: y + half * 0.45),
                          control2: CGPoint(x: body.minX - pointerLength + 1, y: y + 2))
            path.addCurve(to: CGPoint(x: body.minX, y: y - half),
                          control1: CGPoint(x: body.minX - pointerLength + 1, y: y - 2),
                          control2: CGPoint(x: body.minX, y: y - half * 0.45))
            path.addLine(to: CGPoint(x: body.minX, y: body.minY + radius))
            path.addQuadCurve(to: CGPoint(x: body.minX + radius, y: body.minY),
                              control: CGPoint(x: body.minX, y: body.minY))

        case .right:
            let y = min(max(pointerPosition, body.minY + inset), body.maxY - inset)
            path.move(to: CGPoint(x: body.minX + radius, y: body.minY))
            path.addLine(to: CGPoint(x: body.maxX - radius, y: body.minY))
            path.addQuadCurve(to: CGPoint(x: body.maxX, y: body.minY + radius),
                              control: CGPoint(x: body.maxX, y: body.minY))
            path.addLine(to: CGPoint(x: body.maxX, y: y - half))
            path.addCurve(to: CGPoint(x: body.maxX + pointerLength, y: y),
                          control1: CGPoint(x: body.maxX, y: y - half * 0.45),
                          control2: CGPoint(x: body.maxX + pointerLength - 1, y: y - 2))
            path.addCurve(to: CGPoint(x: body.maxX, y: y + half),
                          control1: CGPoint(x: body.maxX + pointerLength - 1, y: y + 2),
                          control2: CGPoint(x: body.maxX, y: y + half * 0.45))
            path.addLine(to: CGPoint(x: body.maxX, y: body.maxY - radius))
            path.addQuadCurve(to: CGPoint(x: body.maxX - radius, y: body.maxY),
                              control: CGPoint(x: body.maxX, y: body.maxY))
            path.addLine(to: CGPoint(x: body.minX + radius, y: body.maxY))
            path.addQuadCurve(to: CGPoint(x: body.minX, y: body.maxY - radius),
                              control: CGPoint(x: body.minX, y: body.maxY))
            path.addLine(to: CGPoint(x: body.minX, y: body.minY + radius))
            path.addQuadCurve(to: CGPoint(x: body.minX + radius, y: body.minY),
                              control: CGPoint(x: body.minX, y: body.minY))
        }

        path.closeSubpath()
        return path
    }
}
