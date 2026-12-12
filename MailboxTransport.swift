import Foundation

struct MailError: Error, Sendable {
  let code: Int
  init(_ code: Int) { self.code = code }
  var explanation: String {
    switch code {
    case -1743, -1744: "请在「系统设置 → 隐私与安全性 → 自动化」允许注册助手访问「邮件」。"
    case -1712: "读取超时。请打开 Mac 的「邮件」确认已同步，再试一次。"
    case -1728: "找不到收件箱或邮件。请确认账户仍在 Mac 的「邮件」里，然后重新连接。"
    case -1731: "收件箱刚刚发生变化，请重新刷新。"
    case -600, -609: "无法连接 Mac 的「邮件」，请打开它后重试。"
    case -10001: "无法启动收信组件。请从完整的应用包打开注册助手。"
    case -1700, -10101, -10102: "邮件账户或摘要格式无法识别。请在「邮件」确认地址有效，重新连接后再试。"
    case -10105, -10106: "收信组件意外中断。请从完整应用包重新打开注册助手。"
    case -10002: "没有找到对应的收件账户。请先在 Mac 的「邮件」中添加实际收信的邮箱。"
    case -10003: "没有找到原 Gmail 账户。请先在 Mac 的「邮件」中添加 Gmail。"
    default: "读取失败（\(code)），请在 Mac 的「邮件」中检查同步后重试。"
    }
  }
}

@MainActor private final class ReaderJob {
  let child = Process()
  private var timedOut = false
  func stop() {
    if child.isRunning { child.terminate() }
  }
  func perform(_ request: MailRequest) async throws -> [[String]] {
    try Task.checkCancellation()
    let input = Pipe()
    let output = Pipe()
    #if QUICKALIAS_TESTS
      child.executableURL = Bundle.main.bundleURL.appendingPathComponent(
        "Contents/Helpers/FixtureReader")
    #else
      child.executableURL = Bundle.main.bundleURL.appendingPathComponent(
        "Contents/Helpers/MailReader")
    #endif
    child.standardInput = input
    child.standardOutput = output
    child.standardError = FileHandle.nullDevice
    let payload = try JSONEncoder().encode(request)
    do {
      try child.run()
      try input.fileHandleForWriting.write(contentsOf: payload)
      try input.fileHandleForWriting.close()
    } catch {
      stop()
      throw MailError(-10001)
    }
    let deadline = Task {
      try await Task.sleep(for: .seconds(30))
      if child.isRunning {
        timedOut = true
        stop()
      }
    }
    defer { deadline.cancel() }
    let response: Data = await withTaskCancellationHandler {
      await withCheckedContinuation { continuation in
        DispatchQueue.global(qos: .userInitiated).async {
          let data = output.fileHandleForReading.readDataToEndOfFile()
          continuation.resume(returning: data)
        }
      }
    } onCancel: {
      Task { @MainActor in self.stop() }
    }
    try Task.checkCancellation()
    if timedOut { throw MailError(-1712) }
    guard let result = try? JSONDecoder().decode(MailReply.self, from: response) else {
      if response.isEmpty { throw MailError(-10105) }
      throw MailError(-10106)
    }
    if let code = result.failure { throw MailError(code) }
    return result.rows
  }
}

@MainActor enum MailboxTransport {
  static func fetch(_ request: MailRequest) async throws -> [[String]] {
    try await ReaderJob().perform(request)
  }
}
