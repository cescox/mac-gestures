#!/usr/bin/env -S swift -O
// Redraws the README's animated pictures of the window, light and dark, from a debug build started
// with no stored preference and the same gestures bound, so a picture is redrawn, not restaged.
//
//   ./scripts/readme-images.swift <debug app>
//
// Takes over the screen and the pointer: run it where nobody is working, with the installed copy
// quit, from a terminal with Accessibility and Screen Recording. Needs ffmpeg.
import AppKit
import CoreImage
import CryptoKit
import ScreenCaptureKit

let pictures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../.github/readme")
let rowTitle = "1 Tap"
// Twice the width the README shows the pictures at.
let width = 1200
// Long enough for the row to light and its demonstration to begin.
let settling = Duration.seconds(2)
// Long enough for two cycles of any demonstration the pad plays.
let recording = Duration.seconds(8)
// How long the loop's opening pause shows on first play; the rest of it moves to the end.
let lead = 0.5

let work = FileManager.default.temporaryDirectory.appendingPathComponent("readme-images-\(UUID().uuidString)")
var launched: Process?

func fail(_ message: String) -> Never {
    launched?.terminate()
    var lines = ["❌ \(message)"]
    if FileManager.default.fileExists(atPath: work.path) { lines.append("   what was recorded is in \(work.path)") }
    FileHandle.standardError.write(Data((lines.joined(separator: "\n") + "\n").utf8))
    exit(1)
}

@discardableResult
func run(_ tool: String, _ arguments: [String]) -> Int32 {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = [tool] + arguments
    do { try process.run() } catch { fail("cannot run \(tool)") }
    process.waitUntilExit()
    return process.terminationStatus
}

guard CommandLine.arguments.count == 2 else { fail("usage: readme-images.swift <debug app>") }
let appPath = CommandLine.arguments[1]
guard let bundle = Bundle(path: appPath), let executable = bundle.executableURL, let identifier = bundle.bundleIdentifier
else { fail("not an app: \(appPath)") }
guard NSRunningApplication.runningApplications(withBundleIdentifier: identifier).isEmpty
else { fail("quit \(executable.lastPathComponent) first: a second copy would share its settings") }
guard run("which", ["-s", "ffmpeg"]) == 0 else { fail("needs ffmpeg: brew install ffmpeg") }
// While locked, a window can be neither captured nor searched for its row.
guard (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? Bool != true
else { fail("unlock the screen first") }

func key(_ code: Int, _ modifiers: Int) -> String {
    "<dict><key>kind</key><string>keyCombination</string><key>key</key><integer>\(code)</integer><key>modifiers</key><integer>\(modifiers)</integer></dict>"
}
func media(_ key: String) -> String {
    "<dict><key>kind</key><string>mediaKey</string><key>mediaKey</key><string>\(key)</string></dict>"
}
let middleClick = "<dict><key>kind</key><string>middleClick</string></dict>"
let calculator = "<dict><key>kind</key><string>openApp</string><key>url</key><string>file:///System/Applications/Calculator.app/</string></dict>"

// ⌘T and ⌘W, as key code and modifiers in the stored format.
let bound = [
    "action.global.3F.click": key(17, 16),
    "action.global.3F.tap.1": middleClick,
    "action.global.3F.tap.2": key(13, 16),
    "action.global.3F.tap.3": media("playPause"),
    "action.global.3F.swipe.left": media("previousTrack"),
    "action.global.3F.swipe.right": media("nextTrack"),
    "action.global.3F.swipe.up": calculator,
]
// Every three-finger trackpad setting off, so no row reads as taken by macOS.
let hermetic = [
    "TrackpadThreeFingerTapGesture", "TrackpadThreeFingerDrag",
    "TrackpadThreeFingerHorizSwipeGesture", "TrackpadThreeFingerVertSwipeGesture",
].map { ($0, "<integer>0</integer>") }
let settings = ["hasFinishedOnboarding": "<true/>", "isOn": "<true/>", "SUEnableAutomaticChecks": "<false/>"]
    .merging(bound) { $1 }.merging(hermetic) { $1 }
    .flatMap { ["-\($0.key)", $0.value] }

// Either look whatever this Mac is set to: the first forces light, the second dark.
let looks = [
    ("light", ["-NSRequiresAquaSystemAppearance", "<true/>"]),
    ("dark", ["-AppleInterfaceStyle", "Dark"]),
]

func launch(looking look: [String]) -> Process {
    let process = Process()
    process.executableURL = executable
    process.arguments = settings + look
    process.environment = ProcessInfo.processInfo.environment.merging(["CLEAN_LAUNCH": "1"]) { $1 }
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    do { try process.run() } catch { fail("cannot start \(executable.path)") }
    return process
}

func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
    var value: AnyObject?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}

func button(titled title: String, in element: AXUIElement) -> AXUIElement? {
    if attribute(element, kAXRoleAttribute) as? String == kAXButtonRole,
       [kAXDescriptionAttribute, kAXTitleAttribute].contains(where: { attribute(element, $0) as? String == title }) {
        return element
    }
    let children = attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
    return children.lazy.compactMap { button(titled: title, in: $0) }.first
}

/// Rests the pointer on the row, as a person hovering it would. Moves through it rather than
/// warping there, since a warp posts no move and hover tracking never hears of it.
func hover(_ title: String, in pid: pid_t) {
    guard AXIsProcessTrusted() else { fail("give this terminal Accessibility, to find the row") }
    guard let row = button(titled: title, in: AXUIElementCreateApplication(pid)),
          let position = attribute(row, kAXPositionAttribute), let size = attribute(row, kAXSizeAttribute)
    else { fail("no row titled \(title)") }
    var origin = CGPoint.zero, extent = CGSize.zero
    AXValueGetValue(position as! AXValue, .cgPoint, &origin)
    AXValueGetValue(size as! AXValue, .cgSize, &extent)
    for step in [-2.0, -1.0, 0.0] {
        let point = CGPoint(x: origin.x + extent.width / 2 + step, y: origin.y + extent.height / 2)
        CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: .left)?
            .post(tap: .cghidEventTap)
        usleep(50_000)
    }
}

/// One frame as written, and when it arrived.
struct Frame {
    let file: String
    let time: Double
    let digest: SHA256.Digest
}

final class Recorder: NSObject, SCStreamOutput, @unchecked Sendable {
    private let folder: URL
    private let context = CIContext()
    private let lock = NSLock()
    private let writing = DispatchGroup()
    private var start: CMTime?
    private var count = 0
    private var kept: [Frame] = []

    init(into folder: URL) { self.folder = folder }

    func frames() -> [Frame] {
        writing.wait()
        return lock.withLock { kept.sorted { $0.time < $1.time } }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        let info = CMSampleBufferGetSampleAttachmentsArray(buffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]]
        guard type == .screen, let pixels = buffer.imageBuffer,
              info?.first?[.status] as? Int == SCFrameStatus.complete.rawValue else { return }
        let time = buffer.presentationTimeStamp
        let (index, seconds) = lock.withLock {
            if start == nil { start = time }
            defer { count += 1 }
            return (count, (time - start!).seconds)
        }
        // Copied and handed off at once: a frame still held when the next is due is dropped, and
        // encoding one takes longer than a frame lasts.
        let width = CVPixelBufferGetWidth(pixels), height = CVPixelBufferGetHeight(pixels)
        CVPixelBufferLockBaseAddress(pixels, .readOnly)
        let base = CVPixelBufferGetBaseAddress(pixels)!, stride = CVPixelBufferGetBytesPerRow(pixels)
        var bytes = Data(capacity: width * height * 4)
        for row in 0..<height { bytes.append(base.advanced(by: row * stride).assumingMemoryBound(to: UInt8.self), count: width * 4) }
        CVPixelBufferUnlockBaseAddress(pixels, .readOnly)
        DispatchQueue.global().async(group: writing) { [self] in
            let file = String(format: "f%04d.png", index)
            let image = CIImage(
                bitmapData: bytes, bytesPerRow: width * 4, size: CGSize(width: width, height: height),
                format: .BGRA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)
            try? context.writePNGRepresentation(
                of: image, to: folder.appendingPathComponent(file), format: .RGBA8,
                colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)
            let frame = Frame(file: file, time: seconds, digest: SHA256.hash(data: bytes))
            lock.withLock { kept.append(frame) }
        }
    }
}

/// A picture's pixels in sRGB, to compare and copy one at a time.
struct Bitmap {
    let width: Int
    let height: Int
    var pixels: [UInt32]

    init(_ url: URL) {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { fail("cannot read \(url.path)") }
        width = image.width
        height = image.height
        pixels = [UInt32](repeating: 0, count: width * height)
        pixels.withUnsafeMutableBytes { bytes in
            Bitmap.context(bytes.baseAddress, width, height).draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    func write(to url: URL) {
        var pixels = pixels
        let image = pixels.withUnsafeMutableBytes { Bitmap.context($0.baseAddress, width, height).makeImage()! }
        let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, image, nil)
        CGImageDestinationFinalize(destination)
    }

    private static func context(_ data: UnsafeMutableRawPointer?, _ width: Int, _ height: Int) -> CGContext {
        CGContext(
            data: data, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    }
}

/// The row hovered, a still picture of the window, then every frame of it for a while.
func record(_ pid: pid_t, into folder: URL) async throws -> (frames: [Frame], still: Bitmap) {
    let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
    guard let window = content.windows.first(where: { $0.owningApplication?.processID == pid && $0.windowLayer == 0 })
    else { fail("no window: is the screen locked?") }
    hover(rowTitle, in: pid)
    try await Task.sleep(for: settling)
    // With its shadow, as macOS draws a window. Taken before the capture starts, which puts an
    // indicator over the window's title bar buttons.
    let stillFile = folder.appendingPathComponent("still.png")
    run("screencapture", ["-x", "-l", "\(window.windowID)", stillFile.path])
    let still = Bitmap(stillFile)
    let config = SCStreamConfiguration()
    config.ignoreShadowsSingleWindow = false
    config.shouldBeOpaque = false
    config.width = still.width
    config.height = still.height
    config.pixelFormat = kCVPixelFormatType_32BGRA
    config.colorSpaceName = CGColorSpace.sRGB
    config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
    config.showsCursor = false
    config.queueDepth = 8
    let recorder = Recorder(into: folder)
    let stream = SCStream(filter: SCContentFilter(desktopIndependentWindow: window), configuration: config, delegate: nil)
    try stream.addStreamOutput(recorder, type: .screen, sampleHandlerQueue: DispatchQueue(label: "frames"))
    try await stream.startCapture()
    try await Task.sleep(for: recording)
    try await stream.stopCapture()
    return (recorder.frames(), still)
}

/// A picture shown for a while, merging frames that repeat it.
struct Shown {
    var file: String
    let digest: SHA256.Digest
    let start: Double
    var duration = 0.0
}

/// The frames of one cycle, cut at a pause the animation makes once per cycle: a moving picture
/// never repeats exactly from one cycle to the next, but a picture it rests on does.
func cycle(of frames: [Frame]) -> [Shown] {
    var shown: [Shown] = []
    for frame in frames where shown.last?.digest != frame.digest {
        shown.append(Shown(file: frame.file, digest: frame.digest, start: frame.time))
    }
    for i in shown.indices.dropLast() { shown[i].duration = shown[i + 1].start - shown[i].start }
    // The last is cut off by the end of the recording, the first may have been by its start.
    let measured = Array(shown.indices.dropFirst().dropLast())
    // Longer than any frame of a moving picture, which lasts one refresh of the display. A moving
    // frame can last as long when the capture drops the next ones, but it never comes back.
    let held = measured.filter { shown[$0].duration > 0.1 }
    let pauses = held.filter { i in held.count { shown[$0].digest == shown[i].digest } > 1 }
    let digests = pauses.map { shown[$0].digest }
    guard let period = (1...max(1, (digests.count - 1) / 2)).first(where: { p in
        digests.indices.dropLast(p).allSatisfy { digests[$0] == digests[$0 + p] }
    }), digests.count > 2 * period else { fail("no repeating animation: does the row play one on hover?") }
    let opening = (0..<period).first { k in
        digests[k..<(k + period)].filter { $0 == digests[k] }.count == 1
    } ?? 0
    return Array(shown[pauses[opening]..<pauses[opening + period]])
}

/// The cycle drawn over the still picture, taking from each frame only what moves during the
/// cycle, so the indicator a capture puts on the window never shows.
func compose(_ loop: [Shown], over still: Bitmap, in folder: URL) -> [Shown] {
    let first = Bitmap(folder.appendingPathComponent(loop[0].file))
    var moving = [Bool](repeating: false, count: first.pixels.count)
    for shown in loop.dropFirst() {
        let frame = Bitmap(folder.appendingPathComponent(shown.file))
        for i in moving.indices where frame.pixels[i] != first.pixels[i] { moving[i] = true }
    }
    return loop.map { shown in
        let frame = Bitmap(folder.appendingPathComponent(shown.file))
        var picture = still
        for i in moving.indices where moving[i] { picture.pixels[i] = frame.pixels[i] }
        var drawn = shown
        drawn.file = "drawn-" + shown.file
        picture.write(to: folder.appendingPathComponent(drawn.file))
        return drawn
    }
}

for (appearance, look) in looks {
    let folder = work.appendingPathComponent(appearance)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let app = launch(looking: look)
    launched = app
    try await Task.sleep(for: .seconds(3))
    // Opening the running app again shows its window.
    run("open", [appPath])
    try await Task.sleep(for: .seconds(2))
    let (frames, still) = try await record(app.processIdentifier, into: folder)
    app.terminate()
    app.waitUntilExit()
    launched = nil
    var loop = compose(cycle(of: frames), over: still, in: folder)
    if loop[0].duration > lead {
        var rest = loop[0]
        rest.duration -= lead
        loop[0].duration = lead
        loop.append(rest)
    }
    // Each picture read in milliseconds: at the frame rate ffmpeg assumes for a still picture, the
    // frames of a moving one would round to nothing and be dropped. The concat list drops the last
    // duration, so the muxer is given it.
    let list = ["ffconcat version 1.0"] + loop.map {
        "file '\($0.file)'\noption framerate 1000\nduration \(String(format: "%.3f", $0.duration))"
    }
    let listFile = folder.appendingPathComponent("cycle.txt")
    try (list.joined(separator: "\n") + "\n").write(to: listFile, atomically: true, encoding: .utf8)
    let output = pictures.appendingPathComponent("window-\(appearance).png").standardizedFileURL
    guard run("ffmpeg", [
        "-loglevel", "error", "-y", "-f", "concat", "-safe", "0", "-i", listFile.path, "-fps_mode", "passthrough",
        "-vf", "scale=\(width):-1:flags=lanczos", "-pix_fmt", "rgba", "-plays", "0",
        "-final_delay", String(format: "%.3f", loop.last!.duration), "-f", "apng", output.path,
    ]) == 0 else { fail("ffmpeg could not assemble \(output.lastPathComponent)") }
    print(String(format: "✅ %@: a cycle of %d frames lasting %.2f s", output.lastPathComponent, loop.count, loop.reduce(0) { $0 + $1.duration }))
}
try? FileManager.default.removeItem(at: work)
