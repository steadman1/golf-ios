import CoreGraphics
import Foundation
import GolfCore
import GolfDesign
import GolfTable
import GolfTestSupport
import ImageIO
import SwiftUI
import Testing
import UniformTypeIdentifiers

@MainActor @Suite struct TableRenderTests {
    @Test(arguments: CapturedTable.kinds)
    func rendersEveryCapturedTableAtPhoneSizes(kind: String) throws {
        let decoder = JSONDecoder()
        let sizes = [CGSize(width: 375, height: 667), CGSize(width: 402, height: 874)]
        let captures = try CapturedTable.all(kind)
        for capture in captures {
            let table = try decoder.decode(TableSnapshot.self, from: capture.data)
            for size in sizes {
                let view = TableBoardView(table: table)
                    .golfTheme(.golf)
                    .frame(width: size.width, height: size.height)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 1
                let image = try #require(renderer.cgImage, "\(capture) at \(size) failed to render")
                #expect(image.width > 0 && image.height > 0)
                #expect(!isBlank(image), "\(capture) at \(size) rendered blank")
                if size.width == 375, capture.index == 0 {
                    writePNG(image, name: "\(kind)-375x667.png")
                }
            }
        }
    }

    private func writePNG(_ image: CGImage, name: String) {
        guard let dir = ProcessInfo.processInfo.environment["TABLE_RENDER_DIR"] else { return }
        let folder = URL(fileURLWithPath: dir, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(name)
        guard
            let dest = CGImageDestinationCreateWithURL(
                url as CFURL,
                UTType.png.identifier as CFString,
                1,
                nil
            )
        else { return }
        CGImageDestinationAddImage(dest, image, nil)
        CGImageDestinationFinalize(dest)
    }

    private func isBlank(_ image: CGImage) -> Bool {
        let width = image.width
        let height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        guard
            let context = CGContext(
                data: &bytes,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else { return true }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        guard bytes.count >= 4 else { return true }
        let firstR = bytes[0]
        let firstG = bytes[1]
        let firstB = bytes[2]
        let firstA = bytes[3]
        for offset in stride(from: 4, to: bytes.count, by: 64) {
            if bytes[offset] != firstR
                || bytes[offset + 1] != firstG
                || bytes[offset + 2] != firstB
                || bytes[offset + 3] != firstA
            {
                return false
            }
        }
        return true
    }
}
