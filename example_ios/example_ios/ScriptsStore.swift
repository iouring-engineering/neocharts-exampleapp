// apps/example_ios/example_ios/ScriptsStore.swift
//
// The demo's saved scripts, one JSON array in UserDefaults. When nothing is
// stored yet it seeds the web example's 3 samples. No save limit: the mobile
// SDK never saves. Mirrors the Android example's ScriptsStore.kt.
import Foundation

final class ScriptsStore {

    /// The same key the web example uses in localStorage.
    static let storageKey = "neocharts.example.scripts"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Every script, in the SDK's JSON shape.
    func load() -> [Row] {
        // Corrupt storage starts again from the seed.
        if let raw = defaults.string(forKey: Self.storageKey),
           let stored = try? JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [Row] {
            return stored
        }
        let now = nowMs()
        let seeded: [Row] = Self.samples.map { name, source in
            ["id": UUID().uuidString, "name": name, "source": source, "updatedAt": now]
        }
        write(seeded)
        return seeded
    }

    /// Creates `script` (no id) or updates it; the saved script.
    func save(_ script: Row) -> Row {
        var saved = script
        if (saved["id"] as? String)?.isEmpty ?? true { saved["id"] = UUID().uuidString }
        saved["updatedAt"] = nowMs()
        let id = saved["id"] as? String
        write(load().filter { $0["id"] as? String != id } + [saved])
        return saved
    }

    func delete(_ scriptId: String) {
        write(load().filter { $0["id"] as? String != scriptId })
    }

    private func write(_ scripts: [Row]) {
        if let text = try? JSON.string(scripts) { defaults.set(text, forKey: Self.storageKey) }
    }

    private func nowMs() -> Int64 { Int64(Date().timeIntervalSince1970 * 1000) }

    /// The web example's samples (`example_web/src/neoChartsHost.ts`).
    private static let samples: [(String, String)] = [
        ("MA Cross", #"""
        //@version=6
        indicator("MA Cross", overlay = true)
        fastLength = input.int(9, "Fast", minval = 1)
        slowLength = input.int(21, "Slow", minval = 1)
        fast = ta.sma(close, fastLength)
        slow = ta.sma(close, slowLength)
        plot(fast, "Fast", color = color.blue)
        plot(slow, "Slow", color = color.orange)
        plotshape(ta.crossover(fast, slow), "Cross", shape.triangleup, location.belowbar, color.green)

        """#),
        ("RSI Bands", #"""
        //@version=6
        indicator("RSI Bands", overlay = false, precision = 2)
        len = input.int(14, "Length", minval = 1)
        src = input.source(close, "Source")
        r = ta.rsi(src, len)
        plot(r, "RSI", color = color.purple)
        h70 = hline(70, "Upper", color = color.red)
        h30 = hline(30, "Lower", color = color.green)
        fill(h70, h30, #9C27B01A, "Band")

        """#),
        ("MACD Histogram", #"""
        //@version=6
        indicator("MACD Histogram", "MACD", overlay = false)
        fast = input.int(12, "Fast", minval = 1)
        slow = input.int(26, "Slow", minval = 1)
        signalLength = input.int(9, "Signal", minval = 1)
        [macdLine, signalLine, hist] = ta.macd(close, fast, slow, signalLength)
        histColor = hist >= 0 ? (hist > hist[1] ? #26A69A : #B2DFDB) : (hist < hist[1] ? #FF5252 : #FFCDD2)
        plot(hist, "Histogram", color = histColor, style = plot.style_columns)
        plot(macdLine, "MACD", color = #2962FF)
        plot(signalLine, "Signal", color = #FF6D00)
        hline(0, "Zero", color = #787B86)

        """#),
    ]
}
