import Foundation

enum CodexError: LocalizedError {
    case notFound, failed(String), noResponse
    var errorDescription: String? {
        switch self {
        case .notFound: L10n.codexNotFound
        case .failed(let message): message
        case .noResponse: L10n.codexNoResponse
        }
    }
}
enum CodexClient {
    private static func executable() throws -> URL {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let environmentPath = ProcessInfo.processInfo.environment["PATH"] ?? ""
        var directories = environmentPath.split(separator: ":").map(String.init)

        directories += ["\(home)/.local/bin", "\(home)/.npm-global/bin", "\(home)/.volta/bin", "\(home)/.bun/bin", "/opt/homebrew/bin", "/usr/local/bin"]
        let nvm = "\(home)/.nvm/versions/node"

        if let versions = try? FileManager.default.contentsOfDirectory(atPath: nvm) {
            directories += versions.sorted { $0.localizedStandardCompare($1) == .orderedDescending }.map { "\(nvm)/\($0)/bin" }
        }

        for directory in directories where directory.hasPrefix("/") {
            let candidate = URL(fileURLWithPath: directory).appendingPathComponent("codex")
            if FileManager.default.isExecutableFile(atPath: candidate.path) {
                return candidate
            }
        }

        throw CodexError.notFound
    }

    private static func configure(_ process: Process, executable: URL) {
        process.executableURL = executable
        var environment = ProcessInfo.processInfo.environment
        let path = environment["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
        // npm-installed Codex may use a node interpreter alongside the executable.
        environment["PATH"] = executable.deletingLastPathComponent().path + ":" + path + ":/opt/homebrew/bin:/usr/local/bin"
        process.environment = environment
    }

    static func isLoggedIn() throws -> Bool {
        let executable = try executable()
        let process = Process()

        configure(process, executable: executable)

        process.arguments = ["login", "status"]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()

        return process.terminationStatus == 0
    }

    static func login() throws {
        let executable = try executable()
        let process = Process()

        configure(process, executable: executable)

        process.arguments = ["login"]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice

        try process.run()
        process.waitUntilExit()

        guard process.terminationStatus == 0
        else {
            throw CodexError.failed(L10n.codexLoginError)
        }
    }

    private static func send(_ text: String, to handle: FileHandle) throws {
        let data = Data((text + "\n").utf8)
        try handle.write(contentsOf: data)
    }

    static func read() throws -> RateSnapshot {
        let executable = try executable()
        let process = Process()

        configure(process, executable: executable)
        process.arguments = ["app-server"]

        let input = Pipe()
        let output = Pipe()

        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice

        try process.run()

        // A bounded process prevents a stalled server from blocking refresh forever.
        let timeout = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 15, execute: timeout)

        defer {
            timeout.cancel()
            try? input.fileHandleForWriting.close()
            if process.isRunning {
                process.terminate()
            }
            process.waitUntilExit()
        }

        try send(#"{"id":0,"method":"initialize","params":{"clientInfo":{"name":"usage_limits","title":"Usage Limits","version":"1.0"}}}"#, to: input.fileHandleForWriting)
        var buffer = Data()
        while let byte = try output.fileHandleForReading.read(upToCount: 1),
                !byte.isEmpty {
            if byte[byte.startIndex] != 10 {
                buffer.append(byte)
                continue
            }

            defer {
                buffer.removeAll(keepingCapacity: true)
            }

            guard let object = (try? JSONSerialization.jsonObject(with: buffer)) as? [String: Any],
                  let id = object["id"] as? Int
            else {
                continue
            }

            if let failure = object["error"] as? [String: Any] {
                throw CodexError.failed(failure["message"] as? String ?? L10n.codexGenericError)
            }

            if id == 0 {
                try send(#"{"method":"initialized","params":{}}"#, to: input.fileHandleForWriting)
                try send(#"{"id":1,"method":"account/rateLimits/read","params":{}}"#, to: input.fileHandleForWriting)
            } else if id == 1 {
                let response = try JSONDecoder().decode(RPCResponse.self, from: buffer)
                if let snapshot = response.snapshot {
                    return snapshot
                }
                throw CodexError.noResponse
            }
        }

        throw CodexError.noResponse
    }
}
