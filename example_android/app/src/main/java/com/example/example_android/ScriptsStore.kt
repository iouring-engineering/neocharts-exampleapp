package com.example.example_android

import java.util.UUID

/**
 * The demo's saved scripts, one JSON array in a stored string ([read] and
 * [write]: SharedPreferences in the app, a variable in tests). When nothing
 * is stored yet it seeds the web example's 3 samples. No save limit: the
 * mobile SDK never saves.
 */
class ScriptsStore(private val read: () -> String?, private val write: (String) -> Unit) {

    /** Every script, as the SDK's JSON array. */
    fun load(): String = Json.stringify(scripts())

    /** Creates the script in [json] (no id) or updates it; the saved script's JSON. */
    fun save(json: String): String {
        val script = LinkedHashMap(Json.parseObject(json))
        script["id"] = (script["id"] as? String)?.takeIf { it.isNotBlank() } ?: UUID.randomUUID().toString()
        script["updatedAt"] = System.currentTimeMillis()
        write(Json.stringify(scripts().filter { it["id"] != script["id"] } + script))
        return Json.stringify(script)
    }

    fun delete(id: String) = write(Json.stringify(scripts().filter { it["id"] != id }))

    @Suppress("UNCHECKED_CAST")
    private fun scripts(): List<Map<String, Any?>> {
        // Corrupt storage starts again from the seed.
        val stored = read()?.let { runCatching { Json.parseArray(it) }.getOrNull() }
        if (stored != null) return stored.map { it as Map<String, Any?> }
        val now = System.currentTimeMillis()
        val seeded = SAMPLES.map { (name, source) ->
            mapOf("id" to UUID.randomUUID().toString(), "name" to name, "source" to source, "updatedAt" to now)
        }
        write(Json.stringify(seeded))
        return seeded
    }
}

/** The web example's samples (`example_web/src/neoChartsHost.ts`). */
private val SAMPLES = listOf(
    "MA Cross" to """//@version=6
indicator("MA Cross", overlay = true)
fastLength = input.int(9, "Fast", minval = 1)
slowLength = input.int(21, "Slow", minval = 1)
fast = ta.sma(close, fastLength)
slow = ta.sma(close, slowLength)
plot(fast, "Fast", color = color.blue)
plot(slow, "Slow", color = color.orange)
plotshape(ta.crossover(fast, slow), "Cross", shape.triangleup, location.belowbar, color.green)
""",
    "RSI Bands" to """//@version=6
indicator("RSI Bands", overlay = false, precision = 2)
len = input.int(14, "Length", minval = 1)
src = input.source(close, "Source")
r = ta.rsi(src, len)
plot(r, "RSI", color = color.purple)
h70 = hline(70, "Upper", color = color.red)
h30 = hline(30, "Lower", color = color.green)
fill(h70, h30, #9C27B01A, "Band")
""",
    "MACD Histogram" to """//@version=6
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
""",
)
