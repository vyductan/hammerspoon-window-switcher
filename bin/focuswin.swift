// Focus one window the way AltTab does: SkyLight "user generated" front-process + make-key event.
// Usage: focuswin <pid> <windowID>   one shot; exit 0 = ok (SkyLight codes on stderr)
//        focuswin --serve            stay running: read "<pid> <windowID>" lines from stdin,
//                                    answer "ok" or "err <code>" per line. Saves ~100ms of
//                                    process start-up on every ⌘Tab.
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

/// Returns nil on success, else a short error code.
func focus(pid: pid_t, wid widIn: UInt32) -> String? {
  var wid = widIn
  var psn = ProcessSerialNumber()
  guard GetProcessForPID(pid, &psn) == noErr else { return "no-psn" }
  let front = _SLPSSetFrontProcessWithOptions(&psn, wid, userGenerated)

  // synthetic "make key window" record, layout matched to AltTab (commit 8cccde9ed4):
  // 0x100-byte zeroed buffer (0xf8 declared length + 8-byte WindowServer read padding),
  // finite off-content point at both global (0x10) and window-relative (0x20) offsets
  // so apps like Telegram/Qt don't trip Q_ASSERT(!qIsNaN(value)) on 0xff/NaN coordinates.
  var point = CGPoint(x: 300_000, y: 300_000)
  var bytes = [UInt8](repeating: 0, count: 0x100)
  bytes[0x04] = 0xf8
  bytes[0x3a] = 0x10
  withUnsafeBytes(of: &point) { raw in
    for i in 0..<raw.count {
      bytes[0x10 + i] = raw[i]
      bytes[0x20 + i] = raw[i]
    }
  }
  withUnsafeBytes(of: &wid) { raw in
    for i in 0..<raw.count { bytes[0x3c + i] = raw[i] }
  }
  bytes.withUnsafeMutableBufferPointer { buf in
    let ptr = buf.baseAddress!
    ptr[0x08] = 0x01
    _ = SLPSPostEventRecordTo(&psn, ptr)
    ptr[0x08] = 0x02
    _ = SLPSPostEventRecordTo(&psn, ptr)
  }
  return front == .success ? nil : "front-\(front.rawValue)"
}

let args = CommandLine.arguments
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
  print("usage: focuswin <pid> <windowID> | focuswin --serve")
  exit(1)
}
if let err = focus(pid: pid, wid: wid) { log(err); exit(3) }
exit(0)
