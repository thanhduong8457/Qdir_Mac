import Darwin
import Foundation

struct TransferUpdate: Sendable {
    let copied: Int64, total: Int64, elapsed: TimeInterval
    var description: String {
        let format = ByteCountFormatter()
        let speed = Double(copied) / max(0.001, elapsed)
        var text = format.string(fromByteCount: copied) + " of " + format.string(fromByteCount: total)
        if elapsed >= 0.5 && speed >= 1 {
            text += " · " + format.string(fromByteCount: Int64(speed)) + "/s"
            text += " · " + String(Int(max(0, Double(total - copied)) / speed)) + "s remaining"
        }
        return text
    }
}
private final class CopyObserver {
    let start = ProcessInfo.processInfo.systemUptime
    var last = 0.0
    let size: Int64, report: @Sendable (TransferUpdate) -> Void
    init(_ size: Int64, _ report: @escaping @Sendable (TransferUpdate) -> Void) {
        self.size = size
        self.report = report
    }
    func changed(_ state: copyfile_state_t) {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - last >= 0.2 else { return }
        last = now
        var bytes: off_t = 0
        if copyfile_state_get(state, UInt32(COPYFILE_STATE_COPIED), &bytes) == 0 {
            report(TransferUpdate(copied: bytes, total: size, elapsed: now - start))
        }
    }
}
enum LocalCopy {
    static func regular(from: URL, to: URL, size: Int64, report: @escaping @Sendable (TransferUpdate) -> Void)
        throws
    {
        guard let state = copyfile_state_alloc() else { throw Failure("Could not allocate transfer state.") }
        defer { copyfile_state_free(state) }
        let observer = CopyObserver(size, report)
        let callback: copyfile_callback_t = { kind, stage, state, _, _, context in
            if Task.isCancelled || stage == COPYFILE_ERR { return COPYFILE_QUIT }
            if kind == COPYFILE_COPY_DATA, stage == COPYFILE_PROGRESS, let state, let context {
                Unmanaged<CopyObserver>.fromOpaque(context).takeUnretainedValue().changed(state)
            }
            return COPYFILE_CONTINUE
        }
        let ptr = unsafeBitCast(callback, to: UnsafeRawPointer.self)
        guard copyfile_state_set(state, UInt32(COPYFILE_STATE_STATUS_CB), ptr) == 0,
            copyfile_state_set(
                state, UInt32(COPYFILE_STATE_STATUS_CTX), Unmanaged.passUnretained(observer).toOpaque()) == 0
        else {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
        try withExtendedLifetime(observer) {
            if copyfile(from.path, to.path, state, UInt32(COPYFILE_ALL | COPYFILE_EXCL | COPYFILE_NOFOLLOW))
                != 0
            {
                let err = errno
                try Task.checkCancellation()
                throw NSError(domain: NSPOSIXErrorDomain, code: Int(err))
            }
        }
    }
}
