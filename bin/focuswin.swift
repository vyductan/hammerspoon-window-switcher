// Focus one window the way AltTab does: SkyLight "user generated" front-process + make-key event.
// Usage: focuswin <pid> <windowID>   one shot; exit 0 = ok (SkyLight codes on stderr)
//        focuswin --serve            stay running: read "<pid> <windowID>" lines from stdin,
//                                    answer "ok" or "err <code>" per line. Saves ~100ms of
//                                    process start-up on every ⌘Tab.
//        focuswin --selftest         verify the synthetic CGSEventRecord byte layout and exit.
import ApplicationServices
import CoreGraphics
import Foundation

@_silgen_name("GetProcessForPID")
func GetProcessForPID(_ pid: pid_t, _ psn: UnsafeMutablePointer<ProcessSerialNumber>) -> OSStatus

@_silgen_name("_SLPSSetFrontProcessWithOptions")
func _SLPSSetFrontProcessWithOptions(_ psn: UnsafeMutablePointer<ProcessSerialNumber>, _ wid: UInt32, _ mode: UInt32) -> CGError

@_silgen_name("SLPSPostEventRecordTo")
func SLPSPostEventRecordTo(_ psn: UnsafeMutablePointer<ProcessSerialNumber>, _ bytes: UnsafeMutablePointer<UInt8>) -> CGError

func log(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }

let userGenerated: UInt32 = 0x200
let recordBufferSize = 0x100
let recordDeclaredLength: UInt8 = 0xf8
let offContentPoint = CGPoint(x: 300_000, y: 300_000)

/// Builds the synthetic down/up CGSEventRecord pair for SLPSPostEventRecordTo.
/// Layout matched to AltTab (commit 8cccde9ed4):
/// - 0x100-byte zeroed buffer (0xf8 declared length + 8-byte WindowServer read padding)
/// - finite off-content point at both global (0x10) and window-relative (0x20) offsets
///   so apps like Telegram/Qt don't trip Q_ASSERT(!qIsNaN(value)) on 0xff/NaN coordinates.
func makeKeyWindowRecords(wid widIn: UInt32) -> ([UInt8], [UInt8]) {
  var wid = widIn
  var point = offContentPoint
  var down = [UInt8](repeating: 0, count: recordBufferSize)
  down[0x04] = recordDeclaredLength
  down[0x3a] = 0x10
  withUnsafeBytes(of: &point) { raw in
    for i in 0..<raw.count {
      down[0x10 + i] = raw[i]
      down[0x20 + i] = raw[i]
    }
  }
  withUnsafeBytes(of: &wid) { raw in
    for i in 0..<raw.count { down[0x3c + i] = raw[i] }
  }
  down[0x08] = 0x01
  var up = down
  up[0x08] = 0x02
  return (down, up)
}

/// Returns nil on success, else a short error code.
func focus(pid: pid_t, wid widIn: UInt32) -> String? {
  var psn = ProcessSerialNumber()
  guard GetProcessForPID(pid, &psn) == noErr else { return "no-psn" }
  let front = _SLPSSetFrontProcessWithOptions(&psn, widIn, userGenerated)

  var (down, up) = makeKeyWindowRecords(wid: widIn)
  down.withUnsafeMutableBufferPointer { buf in
    _ = SLPSPostEventRecordTo(&psn, buf.baseAddress!)
  }
  up.withUnsafeMutableBufferPointer { buf in
    _ = SLPSPostEventRecordTo(&psn, buf.baseAddress!)
  }
  return front == .success ? nil : "front-\(front.rawValue)"
}

func readUnaligned<T>(_ bytes: [UInt8], at offset: Int, as type: T.Type) -> T {
  bytes.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: type) }
}

func runSelfTest() -> Int32 {
  func fail(_ msg: String) -> Int32 {
    log("selftest failed: \(msg)")
    return 1
  }

  for wid: UInt32 in [0x1234_5678, UInt32.max] {
    let (down, up) = makeKeyWindowRecords(wid: wid)
    guard down.count == recordBufferSize && up.count == recordBufferSize else {
      return fail("unexpected buffer size")
    }
    guard readUnaligned(down, at: 0x08, as: UInt32.self) == 1,
          readUnaligned(up, at: 0x08, as: UInt32.self) == 2 else {
      return fail("unexpected down/up event types")
    }
    for r in [down, up] {
      guard readUnaligned(r, at: 0x04, as: UInt32.self) == UInt32(recordDeclaredLength) else {
        return fail("unexpected declared length")
      }
      guard r[0xf8..<recordBufferSize].allSatisfy({ $0 == 0 }) else {
        return fail("trailing WindowServer padding is non-zero")
      }
      for offset in [0x10, 0x20] {
        let p = readUnaligned(r, at: offset, as: CGPoint.self)
        guard p.x.isFinite && p.y.isFinite && p == offContentPoint && p != .zero else {
          return fail("invalid coordinate at offset \(offset): \(p)")
        }
      }
      guard r[0x3a] == 0x10, readUnaligned(r, at: 0x3c, as: UInt32.self) == wid else {
        return fail("invalid flag or window id")
      }
    }
    var patchedUp = up
    patchedUp[0x08] = down[0x08]
    guard patchedUp == down else {
      return fail("up record differs from down outside offset 0x08")
    }
  }

  print("selftest ok")
  return 0
}

let args = CommandLine.arguments
if args.count == 2 && args[1] == "--selftest" {
  exit(runSelfTest())
}
if args.count == 2 && args[1] == "--serve" {
  setvbuf(stdout, nil, _IOLBF, 0)
  while let line = readLine() {
    let parts = line.split(separator: " ")
    guard parts.count == 2, let pid = pid_t(parts[0]), let wid = UInt32(parts[1]) else {
      print("err usage"); continue
    }
    if let err = focus(pid: pid, wid: wid) { print("err \(err)") } else { print("ok") }
  }
  exit(0)
}

guard args.count == 3, let pid = pid_t(args[1]), let wid = UInt32(args[2]) else {
  print("usage: focuswin <pid> <windowID> | focuswin --serve | focuswin --selftest")
  exit(1)
}
if let err = focus(pid: pid, wid: wid) { log(err); exit(3) }
exit(0)
