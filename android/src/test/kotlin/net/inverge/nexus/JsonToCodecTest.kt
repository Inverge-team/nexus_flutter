package net.inverge.nexus

import io.flutter.plugin.common.StandardMessageCodec
import org.json.JSONObject
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull
import kotlin.test.assertTrue

internal class JsonToCodecTest {
    private fun convert(json: String): Map<*, *> = jsonToCodec(JSONObject(json)) as Map<*, *>

    @Test
    fun nestedObject_becomesHashMap() {
        val out = convert("""{"a":{"b":{"c":"d"}}}""")
        val a = out["a"] as HashMap<*, *>
        assertEquals(hashMapOf("c" to "d"), a["b"])
    }

    @Test
    fun arrayOfObjects_becomesListOfMaps() {
        val out = convert("""{"items":[{"id":1},{"id":2}]}""")
        val items = out["items"] as ArrayList<*>
        assertEquals<List<Any?>>(listOf(hashMapOf("id" to 1), hashMapOf("id" to 2)), items)
    }

    @Test
    fun nulls_becomeNull() {
        val out = convert("""{"x":null,"arr":[null,"y"],"o":{"z":null}}""")
        assertTrue(out.containsKey("x"))
        assertNull(out["x"])
        assertEquals<Any?>(listOf(null, "y"), out["arr"])
        assertNull((out["o"] as Map<*, *>)["z"])
    }

    @Test
    fun mixedTypes_keptAsCodecTypes() {
        val out = convert("""{"s":"t","b":true,"i":7,"l":9007199254740993,"d":1.5}""")
        assertEquals("t", out["s"])
        assertEquals(true, out["b"])
        assertEquals(7, out["i"])
        assertEquals(9007199254740993L, out["l"])
        assertEquals(1.5, out["d"])
    }

    @Test
    fun unknownType_becomesString() {
        val id = java.util.UUID.fromString("00000000-0000-0000-0000-000000000001")
        assertEquals(id.toString(), jsonToCodec(id))
    }

    @Test
    fun otherNumbers_stayNumeric() {
        assertEquals(1.25, jsonToCodec(java.math.BigDecimal("1.25")))
        assertEquals(3, jsonToCodec(3.toShort()))
    }

    @Test
    fun convertedOutput_isEncodableByStandardMessageCodec() {
        val raw = JSONObject(
            """{"s":"t","n":null,"i":1,"d":2.5,"b":false,"o":{"k":[1,{"x":null}]},"a":[[],{}]}""",
        )
        val converted = HashMap<String, Any?>()
        for (key in raw.keys()) converted[key] = jsonToCodec(raw.opt(key))
        StandardMessageCodec.INSTANCE.encodeMessage(converted) // must not throw
    }

    @Test
    fun rawJsonValues_areNotEncodable() {
        // The bug this guards: org.json types straight into the codec.
        assertFailsWith<IllegalArgumentException> {
            StandardMessageCodec.INSTANCE.encodeMessage(mapOf("o" to JSONObject("""{"k":1}""")))
        }
    }
}
