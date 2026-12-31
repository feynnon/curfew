import Foundation

// The built command with random arguments, messages and files, in throwaway folders:
// build/momban-tests --command build/momban

extension RandomTests {
    func run(_ command: String, _ args: [String], home: URL, input: Data) -> (crashed: Bool, code: Int32, out: Data) {
        let p = Process(), out = Pipe(), give = Pipe()
        p.executableURL = URL(fileURLWithPath: command); p.arguments = args
        p.environment = ["MOMBAN_DIR": home.path, "HOME": home.path, "CFFIXED_USER_HOME": home.path]
        p.standardOutput = out; p.standardError = FileHandle.nullDevice; p.standardInput = give
        try! p.run()
        try? give.fileHandleForWriting.write(contentsOf: input); try? give.fileHandleForWriting.close()
        let d = out.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
        return (p.terminationReason != .exit, p.terminationStatus, d)
    }

    func arguments() -> [String] {
        let odd = ["", " ", "-1", "-0", "0", "1", "9223372036854775807", "-9223372036854775808", "99999999999999999999", "1e300", "0x10", "nan", "true", "false", "21:45", "24:00", "-:-", "21:45-06:00", "06:00-06:00", "-", "--", "--json", "\u{0301}", "\\", "%s%n", "٥", String(repeating: "7", count: 5000)]
        var a = [dice.pick(["status", "set", "set", "set", "set", "extend", "lock", "unlock", "log", "doctor", "config", "help", "-h", "", "sudo", "off"])]
        if a == ["set"], dice.chance(90) {
            a += [dice.pick(settableFields + ["nachtruhe", "youtube", "linkedin", "linkedin-beitraege", "bildschirm-frei", "nope"]), dice.chance(50) ? dice.pick(odd) : String(dice.int(0...2000))]
        } else { for _ in 0..<dice.int(0...2) { a.append(dice.pick(odd)) } }
        if dice.chance(30) { a.append("--json") }
        return a
    }
    func message() -> Data {
        var body = Data(json(dice.chance(70) ? ["type": dice.pick(["sync", "set"]), "day": junk(), "limits": ["maxPosts": junk()], "youtube": ["usedMs": junk()], "field": dice.pick(["maxPosts", "ytMaxMinutes", "enabled"]), "value": junk()] : junk()).utf8)
        if dice.chance(20) { body = body.prefix(body.count / 2) }
        var n = UInt32(dice.chance(80) ? body.count : dice.pick([0, 1, body.count + 1, 1 << 20, Int(UInt32.max)])).littleEndian
        return Data(bytes: &n, count: 4) + body
    }

    /// The night runs from an hour ago for five hours. Whatever the command is given, it runs on.
    func commands(_ command: String) {
        let began = Date(), cal = Calendar.current
        let c = cfgWith { $0.start = clockText(began.addingTimeInterval(-3600), cal); $0.end = clockText(began.addingTimeInterval(4 * 3600), cal); $0.youtubeMinutes = 30 }
        struct Try { var args: [String], input: Data, hurt: Data?, text: String }
        let tries: [Try] = (0..<(240 * rounds)).map { _ in
            let host = dice.chance(25), args = host ? ["chrome-extension://test/"] : arguments(), input = host ? message() + message() : Data()
            let good = try! Store.enc.encode(c), hurt = dice.chance(30) ? good.prefix(dice.int(0...(good.count - 3))) : nil
            return Try(args: args, input: input, hurt: hurt, text: host ? "the message \(input.base64EncodedString())" : args.map { "\"\($0.prefix(60))\"" }.joined(separator: " "))
        }
        var results: [(rule: String, with: String, ok: Bool)] = []
        let mutex = NSLock()
        DispatchQueue.concurrentPerform(iterations: 8) { lane in
            let home = FileManager.default.temporaryDirectory.appendingPathComponent("momban-command-\(UUID().uuidString)"), store = Store(dir: home)
            defer { try? FileManager.default.removeItem(at: home) }
            for i in stride(from: lane, to: tries.count, by: 8) {
                let t = tries[i]
                try! store.save(c); try! store.save(State())
                if let h = t.hurt { try! h.write(to: store.configURL) }
                let r = run(command, t.args, home: home, input: t.input), now = Date()
                var said = [("the command never crashes", !r.crashed && [0, 1, 2, 3].contains(r.code))]
                if t.input.isEmpty {
                    said.append(("the command always says something", !r.out.isEmpty || t.args[0] == "log"))
                    if t.args.contains("--json"), !["config", "help", "-h", "log"].contains(t.args[0]) { said.append(("with --json the answer is JSON", (try? JSONSerialization.jsonObject(with: r.out)) != nil)) }
                }
                var until = Date.distantPast
                if case .locked(let u) = phase(store.loadConfig(), store.loadState(), now: now) { until = u }
                said.append(("nothing given to the command shortens a running night", until >= currentOrNextNight(c, now: now)!.end))
                mutex.lock(); results += said.map { ($0.0, t.text + (t.hurt == nil ? "" : " and a damaged config.json"), $0.1) }; mutex.unlock()
            }
        }
        for r in results {
            if r.ok { passed += 1 } else if told.insert(r.rule).inserted { check(false, "\(r.rule)\n      with \(r.with)\n      again: build/momban-tests --command \(command) --seed \(seed) --rounds \(rounds)") }
        }
        print("command: \(tries.count) calls, seed \(seed), in \(String(format: "%.1f", Date().timeIntervalSince(began))) s")
    }
}
private func clockText(_ d: Date, _ cal: Calendar) -> String { let c = cal.dateComponents([.hour, .minute], from: d); return fmtHM(c.hour! * 60 + c.minute!) }
