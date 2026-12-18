package com.example.example_android

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Test

class ScriptsStoreTest {

    private var stored: String? = null
    private val store = ScriptsStore(read = { stored }, write = { stored = it })

    private fun names() = Json.parseArray(store.load()).map { (it as Map<*, *>)["name"] }

    @Test
    fun theFirstLoadSeedsTheThreeSamplesOnce() {
        val first = store.load()
        assertEquals(listOf("MA Cross", "RSI Bands", "MACD Histogram"), names())
        assertEquals(first, store.load())
    }

    @Test
    fun aSaveCreatesOrUpdatesAndADeleteRemoves() {
        val seeded = Json.parseArray(store.load()).map { (it as Map<*, *>)["id"] as String }
        val created = Json.parseObject(store.save("""{"name":"Mine","source":"indicator(\"M\")"}"""))
        val id = created["id"] as String
        assertNotNull(created["updatedAt"])
        store.save("""{"id":"$id","name":"Renamed","source":""}""")
        store.delete(seeded.first())

        assertEquals(listOf("RSI Bands", "MACD Histogram", "Renamed"), names())
    }
}
