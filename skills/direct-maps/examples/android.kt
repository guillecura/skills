// The API from Android: copy this file into your app. Kotlin, Android 7.0 (API 24); nothing but the platform.
// Its functions wait for the network: call them off the main thread.
//
//     val maps = Maps(context, key = "dm_live_your_key")
//     val found = maps.addresses("Terminal Tres Cruces", near = here)
//     val way = maps.route(from = here, to = found[0].place, heading = location.bearing)
//     val next = way.next(here)
import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.util.Locale
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.hypot

class Maps(context: Context, private val key: String) {
    /** The address that came with your key, and the region. */
    var base = "https://maps.whitebear.io/v1/uy"

    /** Your app's package name, one of the ones your key takes. */
    private val app = context.packageName

    data class Place(val lat: Double, val lon: Double)

    /** What an error says: [error], the word to act on; the message, for whoever reads it. */
    class Refusal(val error: String, message: String, val field: String?) : Exception(message)

    data class Found(val kind: String, val text: String, val town: String, val place: Place, val exact: Boolean)

    data class Credit(val text: String, val url: String)

    /** Something on the road. What its kind doesn't have is null. */
    data class Item(
        val id: String, val kind: String, val place: Place, val meters: Double?, val name: String?, val street: String?,
        val limit: Int?, val line: List<Place>?, val on: Boolean?,
    )

    /** One source's items, and the credit to show with them. */
    data class Listed(val credit: Credit, val items: List<Item>)

    data class Lane(val arrows: List<String>, val take: Boolean)

    data class Step(
        val at: Int, val turn: String, val text: String, val street: String?, val meters: Double, val seconds: Double, val exit: Int?, val lanes: List<Lane>,
    )

    /** The next turn from a place, how many meters to it, and how far the place is from the way. */
    data class Next(val step: Step?, val meters: Double, val off: Double)

    data class Route(val meters: Double, val seconds: Double, val points: List<Place>, val steps: List<Step>, val lists: List<Listed>) {
        /** When [Next.off] stays over some 40 m for a few seconds, ask for another route. */
        fun next(here: Place): Next {
            val k = 111_320.0
            val c = cos(here.lat * PI / 180)
            val along = DoubleArray(points.size)
            var off = Double.MAX_VALUE
            var at = 0.0
            for (i in 1 until points.size) {
                val a = points[i - 1]
                val b = points[i]
                val ax = (a.lon - here.lon) * k * c
                val ay = (a.lat - here.lat) * k
                val dx = (b.lon - a.lon) * k * c
                val dy = (b.lat - a.lat) * k
                val long = hypot(dx, dy)
                val t = if (long > 0) (-(ax * dx + ay * dy) / (long * long)).coerceIn(0.0, 1.0) else 0.0
                val d = hypot(ax + t * dx, ay + t * dy)
                along[i] = along[i - 1] + long
                if (d < off) {
                    off = d
                    at = along[i - 1] + t * long
                }
            }
            val step = steps.firstOrNull { along[it.at] > at + 5 }
            return Next(step, step?.let { along[it.at] - at } ?: 0.0, off)
        }
    }

    // Asking

    fun addresses(text: String, near: Place? = null): List<Found> {
        val place = near?.let { "&near=${it.lat},${it.lon}" }.orEmpty()
        return ask("addresses?q=${URLEncoder.encode(text, "UTF-8")}$place").getJSONArray("results").map {
            Found(it.getString("kind"), it.getString("text"), it.getString("town"), it.place(), it.getBoolean("exact"))
        }
    }

    fun around(place: Place, meters: Int = 5_000, kinds: String = "radar,toll,closed,works"): List<Listed> =
        lists(ask("near?at=${place.lat},${place.lon}&radius=$meters&kinds=$kinds"))

    /** [heading]: the way the car points, so the route doesn't start with a U-turn. */
    fun route(from: Place, to: Place, heading: Float? = null): Route {
        val question = JSONObject()
            .put("from", JSONObject().put("lat", from.lat).put("lon", from.lon).apply { if (heading != null) put("heading", heading.toDouble()) })
            .put("to", JSONObject().put("lat", to.lat).put("lon", to.lon))
            .put("language", Locale.getDefault().toLanguageTag())
        val way = ask("route", question).getJSONArray("routes").getJSONObject(0)
        return Route(
            way.getDouble("meters"), way.getDouble("seconds"), points(way.getString("line")),
            way.getJSONArray("steps").map { s ->
                val lanes = s.optJSONArray("lanes")?.map { l -> Lane(l.getJSONArray("arrows").let { a -> List(a.length()) { a.getString(it) } }, l.getBoolean("take")) }
                Step(s.getInt("at"), s.getString("turn"), s.getString("text"), s.text("street"), s.getDouble("meters"), s.getDouble("seconds"), s.whole("exit"), lanes.orEmpty())
            },
            lists(way),
        )
    }

    private fun ask(path: String, body: JSONObject? = null): JSONObject {
        val connection = URL("$base/$path").openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 10_000
            connection.readTimeout = 20_000
            connection.setRequestProperty("Authorization", "Bearer $key")
            connection.setRequestProperty("X-App-Id", app)
            if (body != null) {
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json")
                connection.outputStream.use { it.write(body.toString().toByteArray()) }
            }
            val good = connection.responseCode == 200
            val said = JSONObject((if (good) connection.inputStream else connection.errorStream).bufferedReader().use { it.readText() })
            if (!good) throw Refusal(said.getString("error"), said.getString("message"), said.text("field"))
            return said
        } finally {
            connection.disconnect()
        }
    }

    // Reading

    private fun lists(answer: JSONObject): List<Listed> = answer.getJSONArray("lists").map { l ->
        val credit = l.getJSONObject("credit")
        Listed(
            Credit(credit.getString("text"), credit.getString("url")),
            l.getJSONArray("items").map { i ->
                Item(
                    i.getString("id"), i.getString("kind"), i.place(), i.optDouble("meters").takeUnless { it.isNaN() }, i.text("name"), i.text("street"),
                    i.whole("limit"), i.text("line")?.let { points(it) }, if (i.has("on")) i.getBoolean("on") else null,
                )
            },
        )
    }

    private fun JSONObject.place() = Place(getDouble("lat"), getDouble("lon"))
    private fun JSONObject.text(name: String): String? = if (isNull(name)) null else getString(name)
    private fun JSONObject.whole(name: String): Int? = if (isNull(name)) null else getInt(name)
    private fun <T> JSONArray.map(read: (JSONObject) -> T): List<T> = List(length()) { read(getJSONObject(it)) }

    companion object {
        /** An encoded polyline of six decimals. */
        fun points(line: String): List<Place> {
            val out = ArrayList<Place>()
            var i = 0
            var lat = 0
            var lon = 0
            fun next(): Int {
                var shift = 0
                var value = 0
                while (i < line.length) {
                    val b = line[i++].code - 63
                    value = value or ((b and 31) shl shift)
                    shift += 5
                    if (b < 32) break
                }
                return if (value and 1 == 0) value shr 1 else (value shr 1).inv()
            }
            while (i < line.length) {
                lat += next()
                lon += next()
                out += Place(lat / 1e6, lon / 1e6)
            }
            return out
        }
    }
}
