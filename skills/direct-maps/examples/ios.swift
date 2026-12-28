// The API from an iPhone: copy this file into your app. Swift 6, iOS 15; only Foundation and Core Location.
//
//     let maps = Maps(key: "dm_live_your_key")
//     let found = try await maps.addresses("Terminal Tres Cruces", near: here).results
//     let way = try await maps.route(from: here, to: found[0].place, heading: location.course)
//     let next = way.next(from: location.coordinate)
//     let longer = try await maps.route(from: here, to: found[0].place, stops: stops, add: another)   // `legs` say where it goes
import CoreLocation
import Foundation

struct Maps: Sendable {
    /// The API, and the region.
    var base = URL(string: "https://maps.whitebear.io/v1/uy")!
    let key: String
    /// Your app's bundle id: how it's told on your key's list.
    var app = Bundle.main.bundleIdentifier ?? ""

    init(key: String) { self.key = key }

    /// What an error says: `error`, the word to act on; `message`, for whoever reads it.
    struct Refusal: Decodable, Error { let error: String, message: String, field: String? }

    struct Found: Decodable, Sendable {
        let kind: String, text: String, town: String, lat: Double, lon: Double, exact: Bool
        var place: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lon) }
    }

    /// Whose something is: its text, linked to its url, wherever what came with it is seen.
    struct Credit: Decodable, Sendable { let text: String, url: URL }

    struct Search: Decodable, Sendable { let results: [Found], credits: [Credit] }

    /// Something on the road. What its kind doesn't have is nil.
    struct Item: Decodable, Sendable {
        let id: String, kind: String, lat: Double, lon: Double, meters: Double?
        let name: String?, street: String?, limit: Int?, line: String?, on: Bool?, brand: String?, fuels: [String]?
    }

    /// One source's items, and the credit to show with them.
    struct List: Decodable, Sendable { let credit: Credit, items: [Item] }

    /// What somebody on the road says there is. `confirmed`, somebody else said so too; `waiting`, nobody else sees it yet; `gone`, it has ended.
    struct Report: Decodable, Sendable {
        let id: String, kind: String, lat: Double, lon: Double, seen: String, until: String?, confirmed: Bool, waiting: Bool?, gone: Bool?, meters: Double?
    }

    // MARK: Asking

    func addresses(_ text: String, near: CLLocationCoordinate2D? = nil) async throws -> Search {
        var query = [URLQueryItem(name: "q", value: text)]
        if let near { query.append(URLQueryItem(name: "near", value: "\(near.latitude),\(near.longitude)")) }
        return try await get("addresses", query)
    }

    func around(_ place: CLLocationCoordinate2D, meters: Int = 5_000, kinds: [String] = ["radar", "toll", "closed", "works"]) async throws -> [List] {
        struct Answer: Decodable { let lists: [List] }
        let answer: Answer = try await get("near", [
            URLQueryItem(name: "at", value: "\(place.latitude),\(place.longitude)"), URLQueryItem(name: "radius", value: String(meters)),
            URLQueryItem(name: "kinds", value: kinds.joined(separator: ",")),
        ])
        return answer.lists
    }

    /// `heading`: the way the car points, so the route doesn't start with a U-turn. A negative one isn't known. `stops`: up to 8 places to stop
    /// at, in their order or, with `best`, in the one that takes the least time. `add`, without `best`: one more of them, put where it adds the
    /// least. The route's `legs` say how they ended up.
    func route(
        from: CLLocationCoordinate2D, to: CLLocationCoordinate2D, heading: Double? = nil,
        stops: [CLLocationCoordinate2D] = [], best: Bool = false, add: CLLocationCoordinate2D? = nil
    ) async throws -> Route {
        struct Place: Encodable {
            let lat: Double, lon: Double, heading: Double?

            init(_ place: CLLocationCoordinate2D, heading: Double? = nil) {
                lat = place.latitude
                lon = place.longitude
                self.heading = heading
            }
        }
        struct Question: Encodable { let from: Place, to: Place, stops: [Place], order: String?, add: Place?, language: String }
        struct Answer: Decodable { let routes: [Route], credits: [Credit] }
        let question = Question(
            from: Place(from, heading: heading.flatMap { $0 >= 0 ? $0 : nil }), to: Place(to), stops: stops.map { Place($0) }, order: best ? "best" : nil,
            add: add.map { Place($0) }, language: Locale.preferredLanguages.first ?? "es")
        let answer: Answer = try await post("route", question)
        var way = answer.routes[0]
        way.credits = answer.credits
        return way
    }

    /// What people say there is around a place. Ask every minute or two.
    func reports(near place: CLLocationCoordinate2D, meters: Int = 5_000) async throws -> [Report] {
        struct Answer: Decodable { let reports: [Report] }
        let answer: Answer = try await get("reports", [URLQueryItem(name: "at", value: "\(place.latitude),\(place.longitude)"), URLQueryItem(name: "radius", value: String(meters))])
        return answer.reports
    }

    /// Reports something: put what comes back in your list yourself. `once` is this touch's own: when no answer comes, send it all again with
    /// the same one and the same place.
    func report(_ kind: String, at place: CLLocationCoordinate2D, once: UUID) async throws -> Report {
        struct Place: Encodable { let lat: Double, lon: Double }
        struct Question: Encodable { let kind: String, at: Place, once: String }
        struct Answer: Decodable { let report: Report }
        let answer: Answer = try await post("reports", Question(kind: kind, at: Place(lat: place.latitude, lon: place.longitude), once: once.uuidString))
        return answer.report
    }

    /// Whether one is still there, by whoever has just gone by it.
    func still(_ report: String, there: Bool) async throws -> Report {
        struct Question: Encodable { let report: String, there: Bool }
        struct Answer: Decodable { let report: Report }
        let answer: Answer = try await post("reports", Question(report: report, there: there))
        return answer.report
    }

    private func post<T: Decodable>(_ path: String, _ question: some Encodable) async throws -> T {
        var request = URLRequest(url: base.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.httpBody = try JSONEncoder().encode(question)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return try await ask(request)
    }

    private func get<T: Decodable>(_ path: String, _ query: [URLQueryItem]) async throws -> T {
        var parts = URLComponents(url: base.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        parts.queryItems = query
        // A + in a query is a space: Foundation leaves it as it is.
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return try await ask(URLRequest(url: parts.url!))
    }

    private func ask<T: Decodable>(_ request: URLRequest) async throws -> T {
        var request = request
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue(app, forHTTPHeaderField: "X-App-Id")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard 200 ..< 300 ~= (response as? HTTPURLResponse)?.statusCode ?? 0 else { throw try JSONDecoder().decode(Refusal.self, from: data) }
        return try JSONDecoder().decode(T.self, from: data)
    }

    // MARK: A route

    struct Route: Decodable, Sendable {
        struct Lane: Decodable, Sendable { let arrows: [String], take: Bool }
        struct Step: Decodable, Sendable { let at: Int, turn: String, text: String, street: String?, meters: Double, seconds: Double, exit: Int?, lanes: [Lane]? }

        /// The part that goes to one of its places: `place`, which, by its name in the question: `stops.0`, the first of them, `add` or `to`.
        /// `steps`, its own among the route's: the first, and the one after the last. The last one is an `arrive`.
        struct Leg: Decodable, Sendable { let place: String, lat: Double, lon: Double, meters: Double, seconds: Double, steps: [Int] }

        let meters: Double, seconds: Double, steps: [Step], lists: [List]
        /// One for each place, in the order it goes to them. The last one is where it ends.
        let legs: [Leg]
        /// The way itself, for your map.
        let points: [CLLocationCoordinate2D]
        /// Whose the way is; each of its lists has its own besides.
        var credits: [Credit] = []

        private enum CodingKeys: String, CodingKey { case meters, seconds, line, steps, lists, legs }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            meters = try c.decode(Double.self, forKey: .meters)
            seconds = try c.decode(Double.self, forKey: .seconds)
            steps = try c.decode([Step].self, forKey: .steps)
            lists = try c.decode([List].self, forKey: .lists)
            legs = try c.decode([Leg].self, forKey: .legs)
            points = Maps.points(try c.decode(String.self, forKey: .line))
        }

        /// Where the car is on the way: the next turn and how many meters to it; how far it is from the way, over some 40 m for a few
        /// seconds, ask for another route; and how far along, that `last` takes the next time. A camera of `lists` is ahead by its
        /// `meters` less `at`.
        func next(from here: CLLocationCoordinate2D, last: Double = 0) -> (step: Step?, meters: Double, off: Double, at: Double) {
            let k = 111_320.0, c = cos(here.latitude * .pi / 180)
            var along = [0.0], best = (off: Double.infinity, at: 0.0), near = best, cost = Double.infinity
            for (a, b) in zip(points, points.dropFirst()) {
                let ax = (a.longitude - here.longitude) * k * c, ay = (a.latitude - here.latitude) * k
                let dx = (b.longitude - a.longitude) * k * c, dy = (b.latitude - a.latitude) * k
                let long = hypot(dx, dy), t = long > 0 ? min(1, max(0, -(ax * dx + ay * dy) / (long * long))) : 0
                let off = hypot(ax + t * dx, ay + t * dy), before = along[along.count - 1], at = before + t * long
                along.append(before + long)
                if off < best.off { best = (off, at) }
                // A street the way goes by twice: what's just ahead of where it was, and not behind.
                if at < last + 500, off + max(0, last - at) < cost { (near, cost) = ((off, at), off + max(0, last - at)) }
            }
            if near.off < 40 { best = near }
            let step = steps.first { along[$0.at] > best.at + 5 }
            return (step, step.map { along[$0.at] - best.at } ?? 0, best.off, best.at)
        }

        /// The places it hasn't got to, by the next step, in their order: what another way is asked with, the last as `to` and the rest as `stops`.
        func left(from step: Step) -> [CLLocationCoordinate2D] {
            legs.filter { steps[$0.steps[1] - 1].at >= step.at }.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
        }
    }

    /// An encoded polyline of six decimals.
    static func points(_ line: String) -> [CLLocationCoordinate2D] {
        var out: [CLLocationCoordinate2D] = [], bytes = line.utf8.makeIterator(), lat = 0, lon = 0
        func next() -> Int? {
            var shift = 0, value = 0
            while let byte = bytes.next(), shift < 40 {
                let b = Int(byte) - 63
                value |= (b & 31) << shift
                shift += 5
                if b < 32 { return value & 1 == 0 ? value >> 1 : ~(value >> 1) }
            }
            return nil
        }
        while let y = next(), let x = next() {
            lat += y
            lon += x
            out.append(CLLocationCoordinate2D(latitude: Double(lat) / 1e6, longitude: Double(lon) / 1e6))
        }
        return out
    }
}
