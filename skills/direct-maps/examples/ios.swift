// The API from an iPhone: copy this file into your app. Swift 6, iOS 15; only Foundation and Core Location.
//
//     let maps = Maps(key: "dm_live_your_key")
//     let found = try await maps.addresses("Terminal Tres Cruces", near: here)
//     let way = try await maps.route(from: here, to: found[0].place, heading: location.course)
//     let next = way.next(from: location.coordinate)
import CoreLocation
import Foundation

struct Maps: Sendable {
    /// The API, and the region.
    var base = URL(string: "https://maps.whitebear.io/v1/uy")!
    let key: String
    /// Your app's bundle id, one of the ones your key takes.
    var app = Bundle.main.bundleIdentifier ?? ""

    init(key: String) { self.key = key }

    /// What an error says: `error`, the word to act on; `message`, for whoever reads it.
    struct Refusal: Decodable, Error { let error: String, message: String, field: String? }

    struct Found: Decodable, Sendable {
        let kind: String, text: String, town: String, lat: Double, lon: Double, exact: Bool
        var place: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lon) }
    }

    struct Credit: Decodable, Sendable { let text: String, url: URL }

    /// Something on the road. What its kind doesn't have is nil.
    struct Item: Decodable, Sendable {
        let id: String, kind: String, lat: Double, lon: Double, meters: Double?
        let name: String?, street: String?, limit: Int?, line: String?, on: Bool?, brand: String?, fuels: [String]?
    }

    /// One source's items, and the credit to show with them.
    struct List: Decodable, Sendable { let credit: Credit, items: [Item] }

    // MARK: Asking

    func addresses(_ text: String, near: CLLocationCoordinate2D? = nil) async throws -> [Found] {
        struct Answer: Decodable { let results: [Found] }
        var query = [URLQueryItem(name: "q", value: text)]
        if let near { query.append(URLQueryItem(name: "near", value: "\(near.latitude),\(near.longitude)")) }
        let answer: Answer = try await get("addresses", query)
        return answer.results
    }

    func around(_ place: CLLocationCoordinate2D, meters: Int = 5_000, kinds: [String] = ["radar", "toll", "closed", "works"]) async throws -> [List] {
        struct Answer: Decodable { let lists: [List] }
        let answer: Answer = try await get("near", [
            URLQueryItem(name: "at", value: "\(place.latitude),\(place.longitude)"), URLQueryItem(name: "radius", value: String(meters)),
            URLQueryItem(name: "kinds", value: kinds.joined(separator: ",")),
        ])
        return answer.lists
    }

    /// `heading`: the way the car points, so the route doesn't start with a U-turn. A negative one isn't known.
    func route(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D, heading: Double? = nil) async throws -> Route {
        struct Place: Encodable { let lat: Double, lon: Double, heading: Double? }
        struct Question: Encodable { let from: Place, to: Place, language: String }
        struct Answer: Decodable { let routes: [Route] }
        let question = Question(
            from: Place(lat: from.latitude, lon: from.longitude, heading: heading.flatMap { $0 >= 0 ? $0 : nil }),
            to: Place(lat: to.latitude, lon: to.longitude, heading: nil), language: Locale.preferredLanguages.first ?? "es")
        var request = URLRequest(url: base.appendingPathComponent("route"))
        request.httpMethod = "POST"
        request.httpBody = try JSONEncoder().encode(question)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let answer: Answer = try await ask(request)
        return answer.routes[0]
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
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw try JSONDecoder().decode(Refusal.self, from: data) }
        return try JSONDecoder().decode(T.self, from: data)
    }

    // MARK: A route

    struct Route: Decodable, Sendable {
        struct Lane: Decodable, Sendable { let arrows: [String], take: Bool }
        struct Step: Decodable, Sendable { let at: Int, turn: String, text: String, street: String?, meters: Double, seconds: Double, exit: Int?, lanes: [Lane]? }

        let meters: Double, seconds: Double, steps: [Step], lists: [List]
        /// The way itself, for your map.
        let points: [CLLocationCoordinate2D]

        private enum CodingKeys: String, CodingKey { case meters, seconds, line, steps, lists }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            meters = try c.decode(Double.self, forKey: .meters)
            seconds = try c.decode(Double.self, forKey: .seconds)
            steps = try c.decode([Step].self, forKey: .steps)
            lists = try c.decode([List].self, forKey: .lists)
            points = Maps.points(try c.decode(String.self, forKey: .line))
        }

        /// The next turn from a place, how many meters to it, and how far the place is from the way: over some 40 m for a few
        /// seconds, ask for another route.
        func next(from here: CLLocationCoordinate2D) -> (step: Step?, meters: Double, off: Double) {
            let k = 111_320.0, c = cos(here.latitude * .pi / 180)
            var along = [0.0], best = (off: Double.infinity, at: 0.0)
            for (a, b) in zip(points, points.dropFirst()) {
                let ax = (a.longitude - here.longitude) * k * c, ay = (a.latitude - here.latitude) * k
                let dx = (b.longitude - a.longitude) * k * c, dy = (b.latitude - a.latitude) * k
                let long = hypot(dx, dy), t = long > 0 ? min(1, max(0, -(ax * dx + ay * dy) / (long * long))) : 0
                let off = hypot(ax + t * dx, ay + t * dy), before = along[along.count - 1]
                along.append(before + long)
                if off < best.off { best = (off, before + t * long) }
            }
            let step = steps.first { along[$0.at] > best.at + 5 }
            return (step, step.map { along[$0.at] - best.at } ?? 0, best.off)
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
