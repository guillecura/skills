// The API from Android: copy this file into your app. Kotlin, Android 7.0 (API 24); nothing but the platform.
// Its functions wait for the network: call them off the main thread.
//
//     val maps = Maps(context, key = "dm_live_your_key")
//     val found = maps.addresses("Terminal Tres Cruces", near = here).results
//     val way = maps.route(from = here, to = found[0].place, heading = location.bearing)
//     val next = way.next(here)
//     val longer = maps.route(from = here, to = found[0].place, stops = stops, add = another)   // its legs say where it goes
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

    /** Your app's package name: how it's told on your key's list. */
    private val app = context.packageName

    data class Place(val lat: Double, val lon: Double)

    /** What an error says: [error], the word to act on; the message, for whoever reads it. */
    class Refusal(val error: String, message: String, val field: String?) : Exception(message)

    data class Found(val kind: String, val text: String, val town: String, val place: Place, val exact: Boolean)

    /** Whose something is: its text, linked to its url, wherever what came with it is seen. */
    data class Credit(val text: String, val url: String)

    data class Search(val results: List<Found>, val credits: List<Credit>)

    /** Something on the road. What its kind doesn't have is null. */
    data class Item(
        val id: String, val kind: String, val place: Place, val meters: Double?, val name: String?, val street: String?,
        val limit: Int?, val line: List<Place>?, val on: Boolean?,
    )

    /** One source's items, and the credit to show with them. */
    data class Listed(val credit: Credit, val items: List<Item>)

    /** What somebody on the road says there is. [confirmed], somebody else said so too; [waiting], nobody else sees it yet; [gone], it has ended. */
    data class Report(
        val id: String, val kind: String, val place: Place, val seen: String, val until: String?, val confirmed: Boolean, val waiting: Boolean, val gone: Boolean, val meters: Double?,
    )

    data class Lane(val arrows: List<String>, val take: Boolean)

    data class Step(
        val at: Int, val turn: String, val text: String, val street: String?, val meters: Double, val seconds: Double, val exit: Int?, val lanes: List<Lane>,
    )

    /**
     * The part that goes to one of its places, [to]. [place], which, by its name in the question: stops.0, the first of them, add or to.
     * [steps], its own among the route's: the last one is an arrive.
     */
    data class Leg(val place: String, val to: Place, val meters: Double, val seconds: Double, val steps: IntRange)

    /** The next turn and how many meters to it, how far the car is from the way, and how far along it. */
    data class Next(val step: Step?, val meters: Double, val off: Double, val at: Double)

    /** [credits], whose the way is; each of its lists has its own besides. [legs], one for each place, in the order it goes to them; it ends in the last. */
    data class Route(
        val meters: Double, val seconds: Double, val points: List<Place>, val steps: List<Step>, val legs: List<Leg>, val lists: List<Listed>, val credits: List<Credit>,
    ) {
        /** The places it hasn't got to, by the next step, in their order: what another way is asked with, the last as to and the rest as stops. */
        fun left(step: Step): List<Place> = legs.filter { steps[it.steps.last].at >= step.at }.map { it.to }

        /**
         * When [Next.off] stays over some 40 m for a few seconds, ask for another route. [last] is the [Next.at] it answered before.
         * A camera of [lists] is ahead by its meters less [Next.at].
         */
        fun next(here: Place, last: Double = 0.0): Next {
            val k = 111_320.0
            val c = cos(here.lat * PI / 180)
            val along = DoubleArray(points.size)
            var off = Double.MAX_VALUE
            var at = 0.0
            var nearOff = Double.MAX_VALUE
            var nearAt = 0.0
            var cost = Double.MAX_VALUE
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
                val spot = along[i - 1] + t * long
                along[i] = along[i - 1] + long
                if (d < off) {
                    off = d
                    at = spot
                }
                // A street the way goes by twice: what's just ahead of where it was, and not behind.
                val now = d + maxOf(0.0, last - spot)
                if (spot < last + 500 && now < cost) {
                    cost = now
                    nearOff = d
                    nearAt = spot
                }
            }
            if (nearOff < 40) {
                off = nearOff
                at = nearAt
            }
            val step = steps.firstOrNull { along[it.at] > at + 5 }
            return Next(step, step?.let { along[it.at] - at } ?: 0.0, off, at)
        }
    }

    // Asking

    fun addresses(text: String, near: Place? = null): Search {
        val place = near?.let { "&near=${it.lat},${it.lon}" }.orEmpty()
        val said = ask("addresses?q=${URLEncoder.encode(text, "UTF-8")}$place")
        return Search(
            said.getJSONArray("results").map { Found(it.getString("kind"), it.getString("text"), it.getString("town"), it.place(), it.getBoolean("exact")) },
            credits(said),
        )
    }

    fun around(place: Place, meters: Int = 5_000, kinds: String = "radar,toll,closed,works"): List<Listed> =
        lists(ask("near?at=${place.lat},${place.lon}&radius=$meters&kinds=$kinds"))

    /**
     * [heading]: the way the car points, so the route doesn't start with a U-turn. [stops]: up to 8 places to stop at, in their order or, with
     * [best], in the one that takes the least time. [add], without [best]: one more of them, put where it adds the least. The route's legs say
     * how they ended up.
     */
    fun route(from: Place, to: Place, heading: Float? = null, stops: List<Place> = emptyList(), best: Boolean = false, add: Place? = null): Route {
        val question = JSONObject()
            .put("from", json(from).apply { if (heading != null) put("heading", heading.toDouble()) })
            .put("to", json(to))
            .put("stops", JSONArray(stops.map { json(it) }))
            .put("language", Locale.getDefault().toLanguageTag())
        if (best) question.put("order", "best")
        if (add != null) question.put("add", json(add))
        val said = ask("route", question)
        val way = said.getJSONArray("routes").getJSONObject(0)
        return Route(
            way.getDouble("meters"), way.getDouble("seconds"), points(way.getString("line")),
            way.getJSONArray("steps").map { s ->
                val lanes = s.optJSONArray("lanes")?.map { l -> Lane(l.getJSONArray("arrows").let { a -> List(a.length()) { a.getString(it) } }, l.getBoolean("take")) }
                Step(s.getInt("at"), s.getString("turn"), s.getString("text"), s.text("street"), s.getDouble("meters"), s.getDouble("seconds"), s.whole("exit"), lanes.orEmpty())
            },
            way.getJSONArray("legs").map { l ->
                val its = l.getJSONArray("steps")
                Leg(l.getString("place"), l.place(), l.getDouble("meters"), l.getDouble("seconds"), its.getInt(0) until its.getInt(1))
            },
            lists(way), credits(said),
        )
    }

    /** What people say there is around a place. Ask every minute or two. */
    fun reports(near: Place, meters: Int = 5_000): List<Report> =
        ask("reports?at=${near.lat},${near.lon}&radius=$meters").getJSONArray("reports").map { report(it) }

    /**
     * Reports something: put what comes back in your list yourself. [once] is this touch's own, a random UUID: when no answer comes, send it all
     * again with the same one and the same place.
     */
    fun report(kind: String, at: Place, once: String): Report =
        report(ask("reports", JSONObject().put("kind", kind).put("at", json(at)).put("once", once)).getJSONObject("report"))

    /** Whether one is still there, by whoever has just gone by it. */
    fun still(report: String, there: Boolean): Report = report(ask("reports", JSONObject().put("report", report).put("there", there)).getJSONObject("report"))

    private fun json(place: Place) = JSONObject().put("lat", place.lat).put("lon", place.lon)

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
            val good = connection.responseCode in 200..299
            val said = JSONObject((if (good) connection.inputStream else connection.errorStream).bufferedReader().use { it.readText() })
            if (!good) throw Refusal(said.getString("error"), said.getString("message"), said.text("field"))
            return said
        } finally {
            connection.disconnect()
        }
    }

    // Reading

    private fun JSONObject.credit() = Credit(getString("text"), getString("url"))

    private fun credits(answer: JSONObject): List<Credit> = answer.getJSONArray("credits").map { it.credit() }

    private fun report(r: JSONObject) = Report(
        r.getString("id"), r.getString("kind"), r.place(), r.getString("seen"), r.text("until"), r.getBoolean("confirmed"), r.optBoolean("waiting"), r.optBoolean("gone"),
        r.optDouble("meters").takeUnless { it.isNaN() },
    )

    private fun lists(answer: JSONObject): List<Listed> = answer.getJSONArray("lists").map { l ->
        Listed(
            l.getJSONObject("credit").credit(),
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
