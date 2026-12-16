import CoreGraphics
import Foundation
import IOSurface
import RoyalVNCKit

/// Turns screen updates into pictures that are always whole.
///
/// The library decodes the next update straight into the memory of the current picture.
/// Showing that memory shows half an old frame and half a new one. So every finished update
/// is copied here first, and the screen only ever gets one of three buffers that nothing
/// else writes to while it is visible. Only the parts that changed are copied.
final class FrameStore {
    private struct Buffer {
        let surface: IOSurface
        /// The part of the picture that changed since this buffer was last filled.
        var stale: CGRect
    }

    let framebuffer: VNCFramebuffer
    private let width: Int
    private let height: Int
    private let rowBytes: Int
    /// The newest finished state of the whole Mac screen.
    private let latest: UnsafeMutableRawPointer
    private var buffers: [Buffer] = []
    private var shown: Int?
    private var lastUpdate = DispatchTime.now()
    private let lock = NSLock()

    private static let bytesPerPixel = 4
    /// The library reports the parts of one update back to back. A pause this long means
    /// that all of them have arrived.
    private static let quietNanoseconds: UInt64 = 300_000

    init?(framebuffer: VNCFramebuffer) {
        width = Int(framebuffer.cgSize.width)
        height = Int(framebuffer.cgSize.height)
        guard width > 0, height > 0 else { return nil }
        self.framebuffer = framebuffer
        rowBytes = framebuffer.surfaceByteCount / height
        latest = .allocate(byteCount: framebuffer.surfaceByteCount, alignment: 64)
        latest.initializeMemory(as: UInt8.self, repeating: 0, count: framebuffer.surfaceByteCount)
        let everything = CGRect(x: 0, y: 0, width: width, height: height)
        for _ in 0..<3 {
            guard let surface = IOSurface(properties: [
                .width: width, .height: height,
                .bytesPerElement: Self.bytesPerPixel,
                .pixelFormat: UInt32(0x42475241)   // 'BGRA'
            ]) else { break }
            buffers.append(Buffer(surface: surface, stale: everything))
        }
        guard buffers.count == 3 else {
            latest.deallocate()
            return nil
        }
    }

    deinit {
        latest.deallocate()
    }

    /// Call from the library's update callback: the picture is complete and still at that moment.
    func take(x: Int, y: Int, width: Int, height: Int) {
        let region = CGRect(x: x, y: y, width: width, height: height)
            .intersection(CGRect(x: 0, y: 0, width: self.width, height: self.height))
        guard !region.isEmpty else { return }
        lock.lock()
        Self.copy(region, from: framebuffer.surfaceAddress, rowBytes: rowBytes, to: latest, rowBytes: rowBytes)
        for index in buffers.indices { buffers[index].stale = buffers[index].stale.union(region) }
        lastUpdate = .now()
        lock.unlock()
    }

    /// The newest whole picture, in a buffer the screen is not using. Call from one queue only.
    func nextPicture() -> IOSurface {
        let candidates = buffers.indices.filter { $0 != shown }
        let index = candidates.first { !buffers[$0].surface.isInUse } ?? candidates[0]
        let surface = buffers[index].surface
        // Locking a surface can wait for the graphics chip. Do that before taking our own lock,
        // because the network thread needs it to hand over the next update.
        surface.lock(options: [], seed: nil)
        lock.lock()
        var waits = 0
        while DispatchTime.now().uptimeNanoseconds - lastUpdate.uptimeNanoseconds < Self.quietNanoseconds, waits < 10 {
            lock.unlock()
            usleep(150)
            waits += 1
            lock.lock()
        }
        let stale = buffers[index].stale
        if !stale.isNull {
            Self.copy(stale, from: latest, rowBytes: rowBytes, to: surface.baseAddress, rowBytes: surface.bytesPerRow)
            buffers[index].stale = .null
        }
        lock.unlock()
        surface.unlock(options: [], seed: nil)
        shown = index
        return surface
    }

    private static func copy(_ region: CGRect, from source: UnsafeRawPointer, rowBytes sourceRow: Int,
                             to target: UnsafeMutableRawPointer, rowBytes targetRow: Int) {
        let left = Int(region.minX) * bytesPerPixel
        let count = Int(region.width) * bytesPerPixel
        for row in Int(region.minY)..<Int(region.maxY) {
            memcpy(target + row * targetRow + left, source + row * sourceRow + left, count)
        }
    }
}

extension IOSurface {
    /// A copy of the picture for drawing code that needs a `CGImage`.
    var image: CGImage? {
        lock(options: .readOnly, seed: nil)
        defer { unlock(options: .readOnly, seed: nil) }
        return CGContext(data: baseAddress, width: width, height: height, bitsPerComponent: 8,
                         bytesPerRow: bytesPerRow, space: CGColorSpaceCreateDeviceRGB(),
                         bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)?
            .makeImage()
    }
}
