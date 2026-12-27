# direct-maps

**Navigation for your app or your site, with a key.** Routes with their turns, lanes and speed limits; addresses down to the door; speed cameras, tolls and stations; and the streets that are closed right now, so that a route goes around them. One HTTP API, JSON in and out, from a browser, a phone or a server. Uruguay today.

```sh
curl -G https://maps.whitebear.io/v1/uy/addresses -H "Authorization: Bearer $KEY" \
  --data-urlencode "q=18 de Julio 1360, Montevideo"
# → { "results": [{ "kind": "address", "text": "Avenida 18 de Julio 1360", "lat": -34.90569, "lon": -56.18617, … }] }

curl https://maps.whitebear.io/v1/uy/route -H "Authorization: Bearer $KEY" -H "Content-Type: application/json" \
  -d '{ "from": { "lat": -34.91296, "lon": -56.19215 }, "to": { "lat": -34.89828, "lon": -56.1775 } }'
# → { "routes": [{ "meters": 3162, "seconds": 290, "steps": [{ "turn": "depart", "text": "Manejá hacia el noroeste por …" }, … ] }] }
```

| You bring | The API answers |
| --- | --- |
| Your app or your site, and its users | The way between two places, and what each turn says, in four languages |
| The map's look: any library, any style | Addresses, corners, towns and places by what's typed |
| The voice, the screens, the alerts | What's on the road: cameras, tolls, works, closed streets, stations |

## Contents

- [Getting started](#getting-started): [your keys](#your-keys), [a key in a page](#a-key-in-a-page), [passes](#passes), [a page that works](#a-page-that-works), [how things are said](#how-things-are-said)
- [Addresses](#addresses)
- [A route](#a-route): [its turns](#its-turns), [following it](#following-it)
- [What's around](#whats-around)
- [What's on the way](#whats-on-the-way)
- [What's on the road](#whats-on-the-road): each kind and its fields
- [A street](#a-street)
- [A region](#a-region)
- [Without a key](#without-a-key)
- [Errors](#errors)
- [Limits](#limits): [past the year's calls](#past-the-years-calls)
- [Versions](#versions)
- [Credits you show](#credits-you-show)
- [Examples](#examples): [the web](#the-web), [iPhone](#iphone), [Android](#android)
- [What to count on](#what-to-count-on)

## Getting started

### Your keys

Get them at [uymap.app/get-map-data](https://uymap.app/get-map-data): two, each shown once, when it's made. From then on they're yours to look after in [your panel](https://maps.whitebear.io/dashboard): what they've used, where they may be used from, and another one in the place of either.

| | For | Its limits |
| --- | --- | --- |
| `dm_live_…` | What your users use | [Your plan's](#limits) |
| `dm_test_…` | Building. In a browser it only works from `localhost` | 60 calls a minute and 1,000 a day, and none of them counts in your plan |

A key goes in a header with every question, never in the address:

```sh
Authorization: Bearer dm_live_your_key
```

The live one is for one of three places, which you say in your panel:

| Used from | You say there | And each question carries |
| --- | --- | --- |
| Your server | Nothing, as it is at first | Nothing else. It doesn't work from a browser |
| A site | Its addresses: `https://app.example.com` | The browser's own `Origin` |
| An app | Its bundle or package id: `com.example.app` | `X-App-Id: com.example.app` |

If a key is lost, or somebody saw it, make another in your panel. The new one works from that moment; the old one stops then, with the passes it made, or goes on for seven days if you have an app to update.

### A key in a page

A key inside a page or an app is there for whoever looks. Its addresses and its ids keep another site from using it, because browsers don't let a page lie about where it is. They don't stop a program written on purpose, which can say it's any page. What it finds is small: each network has its own minute and a tenth of the day's places and ground, the key has a total, and you can change it the moment you see it. If that isn't enough for you, use passes.

### Passes

A pass is a key for a few minutes, that your server gets for each of your users. The key never leaves your server; what's in the page ends by itself.

`POST /v1/{region}/pass`, from your server and with its key:

```json
{ "origin": "https://app.example.com", "minutes": 15, "rate": 60 }
```

```json
{ "pass": "dm_pass_…", "until": "2026-12-27T13:15:00.000Z" }
```

| Field | |
| --- | --- |
| `origin`, `app` | The page or the app that may use it. Say one: without it, whoever has the pass may |
| `minutes` | 1 to 60; 15 unless you say |
| `rate` | Its calls a minute, 1 to 300; 60 unless you say |
| `kinds` | Only some questions: `["route", "near"]`. All unless you say |

The page uses it as a key, `Authorization: Bearer dm_pass_…`, and asks your server for another when it ends (401, `pass`). What it asks counts in your plan. A key that stops takes its passes with it.

### A page that works

[`examples/web.html`](examples/web.html) is a whole navigation page in one file, written with nothing but this document: two addresses, the way between them, its turns, the cameras, the works, and the closed streets in red and white. Paste your test key in it and serve it:

```sh
npx serve -l 3000 .
```

Its map is [MapLibre](https://maplibre.org) with [OpenFreeMap](https://openfreemap.org)'s streets, both free. The API draws nothing: use the map you like.

### How things are said

- **Places** are `lat` and `lon`, in degrees. In a query, `-34.9058,-56.1913`: latitude first.
- **Lines** are [encoded polylines](https://developers.google.com/maps/documentation/utilities/polylinealgorithm) of **six** decimals, not Google's five.
- **Distances** are in `meters`, **times** in `seconds`, **speeds** in km/h, **ways** in degrees from north.
- **Moments** are ISO 8601 with their zone: `2026-12-27T10:00:00-03:00`. A window's hours (`"06:00"`) are the region's own.
- **Paths** start with `/v1/` and a region: `uy`, Uruguay.
- **Fields** may be added. Ignore the ones you don't know, and so with a `kind` or a `turn`.
- An optional field that isn't there isn't known: a camera without a `limit` is one whose limit nobody said.

## Addresses

`GET /v1/{region}/addresses`

| Query | |
| --- | --- |
| `q` | What was typed, 120 characters at most. It needs a word of three letters |
| `near` | `lat,lon`: the street nearby comes before its namesake in another town. Optional |
| `limit` | 1 to 20; 8 unless you say |

```json
{
  "version": "20261221",
  "results": [
    { "kind": "address", "text": "Avenida 18 de Julio 1360", "town": "Montevideo", "lat": -34.90569, "lon": -56.18617, "exact": true }
  ],
  "credits": [{ "text": "…", "url": "https://…" }]
}
```

It finds a door (`Bulevar Artigas 1825`), a corner (`Canelones y Ejido`), a kilometer of a road (`Ruta 5 km 81,5`), a street, a town and a place, with or without accents, whole or half typed. Ask as it's typed, a quarter of a second after the last letter.

`kind` is `address`, `corner`, `street`, `town` or `place`. `exact` is `false` when the door asked for isn't known and this is the nearest one on its street: show its own `text`, which has its number. `town` is the second line: `Trinidad, Flores`. Nothing found is an empty list, not an error.

## A route

`POST /v1/{region}/route`

```json
{
  "from": { "lat": -34.91296, "lon": -56.19215, "heading": 290 },
  "to": { "lat": -34.89828, "lon": -56.1775 },
  "when": "2026-12-27T10:00:00-03:00",
  "language": "es"
}
```

| Field | |
| --- | --- |
| `from`, `to` | The two places. `from.heading`, the way the car points, keeps the route from starting with a U-turn |
| `via` | Up to 8 places to go by, in order. The whole trip is 1,500 km at most, in straight lines; on foot, 50 |
| `mode` | `car`, or `foot`. `car` unless you say |
| `avoid` | A list: `closed`, the streets closed at that moment, and `tolls`. `["closed"]` unless you say |
| `alternatives` | 0, 1 or 2 other ways, when there are |
| `language` | `es`, `en`, `pt` or `de`; `es-UY` will do. The region's own unless you say |
| `when` | The moment of the trip, for the streets that will be closed then. Now unless you say |

```json
{
  "version": "20261221",
  "routes": [
    {
      "meters": 3346,
      "seconds": 335,
      "line": "vk|qaAxhudjBeDfLeIda@iTbhAySd…",
      "steps": [
        { "at": 0, "turn": "depart", "text": "Manejá hacia el noroeste por Rambla República Argentina.", "street": "Rambla República Argentina", "meters": 302, "seconds": 20 },
        { "at": 4, "turn": "right", "text": "Doblá a la derecha hacia Wilson Ferreira Aldunate.", "street": "Wilson Ferreira Aldunate", "meters": 232, "seconds": 19,
          "lanes": [{ "arrows": ["through"], "take": false }, { "arrows": ["through"], "take": false }, { "arrows": ["through", "right"], "take": true }] },
        { "…": "…" },
        { "at": 40, "turn": "arrive", "text": "Tu destino está a la derecha.", "street": null, "meters": 0, "seconds": 0 }
      ],
      "limits": [[0, 60], [4, 45]],
      "lists": [{ "credit": { "text": "…", "url": "https://…" }, "items": [{ "kind": "radar", "street": "Rambla República Helénica", "meters": 177, "limit": 60, "…": "…" }] }]
    }
  ],
  "credits": [{ "text": "…", "url": "https://…" }]
}
```

The best route comes first. When no way is left without a closed street, because the place itself is on one, the route goes through it and its `lists` say so. When there's no way at all, the answer is a 404, `no_route`.

### Its turns

- `at` is the point of `line` where the step begins: the turn itself is there. `meters` and `seconds` are from it to the next one.
- `text` is the sentence to show or say. `street`, the road it goes into, may be `null`.
- `turn` is one of `depart`, `arrive`, `continue`, `slight_right`, `right`, `sharp_right`, `u_turn`, `sharp_left`, `left`, `slight_left`, `ramp`, `ramp_right`, `ramp_left`, `exit_right`, `exit_left`, `keep_straight`, `keep_right`, `keep_left`, `merge`, `roundabout`, `ferry` and `ferry_exit`. A `roundabout` has its `exit`: 2, the second.
- `lanes`, from left to right, only where some take the turn and some don't.
- `limits` says from which point of `line` each speed limit holds, in km/h; `null`, none known.
- `lists` is [what's on the way](#whats-on-the-way), already asked for.

### Following it

Nothing else is asked while the car follows the way: the line and its steps are all it takes. The next turn is the first step past the car:

```js
/** How far to the next turn: `points`, the route's line decoded; `here`, { lat, lon }. */
function next(route, points, here) {
  const k = 111320, c = Math.cos((here.lat * Math.PI) / 180);
  const along = [0];
  let best = { off: Infinity };
  for (let i = 1; i < points.length; i++) {
    const [ax, ay] = [(points[i - 1][0] - here.lon) * k * c, (points[i - 1][1] - here.lat) * k];
    const [dx, dy] = [(points[i][0] - points[i - 1][0]) * k * c, (points[i][1] - points[i - 1][1]) * k];
    const long = Math.hypot(dx, dy), t = long ? Math.max(0, Math.min(1, -(ax * dx + ay * dy) / long ** 2)) : 0;
    const off = Math.hypot(ax + t * dx, ay + t * dy);
    along.push(along[i - 1] + long);
    if (off < best.off) best = { off, at: along[i - 1] + t * long };
  }
  const step = route.steps.find((s) => along[s.at] > best.at + 5);
  return { off: best.off, step, meters: step && along[step.at] - best.at };
}
```

When `off` stays over some 40 meters for a few seconds, the car left the way: ask for another from where it is, with its `heading`. Ask once and wait for the answer, however many positions come meanwhile.

## What's around

`GET /v1/{region}/near`

| Query | |
| --- | --- |
| `at` | `lat,lon` |
| `radius` | 1 to 25,000 meters; 2,000 unless you say. As far as 5,000 it's everything. Past that, what a map seen from far away needs: one of each kind every five kilometers or so, and whole only the lists that are [free for anyone](#without-a-key) |
| `kinds` | Some of `radar`, `toll`, `fuel`, `charger`, `closed`, `works`, with commas. All unless you say |
| `when` | For which moment a street is `on` or not. Now unless you say |

```json
{
  "version": "20261221",
  "lists": [
    {
      "credit": { "text": "Intendencia de Montevideo (datos abiertos)", "url": "https://ckan.montevideo.gub.uy" },
      "items": [
        { "id": "2bmy67my7jl", "kind": "closed", "street": "Tristán Narvaja", "why": "market", "lat": -34.89968, "lon": -56.178951, "meters": 274,
          "line": "~}|paAly~cjBfsAir@…", "when": { "days": [7], "from": "06:00", "to": "16:00" }, "on": true }
      ]
    },
    { "credit": { "text": "© OpenStreetMap contributors", "url": "https://www.openstreetmap.org/copyright" }, "items": [{ "kind": "fuel", "…": "…" }] }
  ]
}
```

There's a list for each source, the nearest first, 250 items at most, and with it [the credit to show](#credits-you-show). Two lists may have the same camera, each as its source knows it: of two within 75 meters, show one.

Ask when the map stops moving, or as the car goes, every few kilometers: an answer is good for five minutes, and it says so in `Cache-Control`.

## What's on the way

`POST /v1/{region}/along`, for a route of your own or one you saved:

```json
{ "line": "vk|qaAxhudjBeDfLeIda@iTbhAySd…", "kinds": ["radar", "toll", "closed"], "when": "2026-12-27T10:00:00-03:00" }
```

The answer is `version` and `lists`, as [around a place](#whats-around), and each list in the order the route finds it: `meters` is how far along the line. Only what the route passes is there: a camera on it, a closed street or works it runs along, with `runs`, how many meters. A street closed at another hour isn't.

A line has 10,000 points and 1,500 km at most.

## What's on the road

Every item has `id`, `kind`, `lat` and `lon`. Its `id` stays the same while it's the same thing.

| `kind` | What it is | Its own fields |
| --- | --- | --- |
| `radar` | A fixed speed camera | `limit`, km/h; `street`; `name`; `route` |
| `toll` | A toll plaza | `name`; `street` |
| `closed` | A street that's closed, now or at some hours | `street`; `line`; `when`; `on`; `why`: `market`, `works`, `event`; `name` |
| `works` | Road works. They don't say that the road is closed | `line`; `name`; `route`; `progress`, 0 to 100; `company` |
| `fuel` | A fuel station | `name`; `brand`; `operator`; `fuels`: `gasoline`, `diesel`, `cng`, `lpg`; `hours` |
| `charger` | A charger for electric cars | `name`; `operator`; `hours`; `sockets`: `type`, `count`, `kw` |

A closed street's `when` has `days` (1 Monday to 7 Sunday) and `from` and `to`, in the region's time; `to` before `from` runs past midnight. Or `starts` and `ends`, two moments. Without `when`, it's closed while it's listed. `on` already says whether it's closed at the moment asked about.

`hours` are written as [OpenStreetMap does](https://wiki.openstreetmap.org/wiki/Key:opening_hours): `Mo-Sa 07:00-22:00`, `24/7`.

## A street

`GET /v1/{region}/street?at=-34.9057,-56.1862`

```json
{ "version": "20261221", "street": "Avenida 18 de Julio", "line": "bbnqaA~{idjBg@oUg@wV", "credits": [{ "text": "…", "url": "https://…" }] }
```

The street at a place and its block, from one corner to the next: to name where somebody is, or to draw what they report closed. With `name`, that street's, when it's near: at a corner both are. Both are `null` with no street within 40 meters.

## A region

`GET /v1/{region}`

```json
{ "region": "uy", "names": { "es": "Uruguay", "en": "Uruguay", "…": "…" }, "version": "20261221", "languages": ["es", "en", "pt", "de"], "units": "km", "box": [-58.7, -35.3, -52.9, -29.9], "credits": [{ "text": "…", "url": "https://…" }] }
```

`box` is west, south, east, north: a place outside gets a 400. `credits` are all of its sources'.

## Without a key

`GET /v1/{region}/open`

In Uruguay, the speed cameras and the works of the national routes are the Ministerio de Transporte y Obras Públicas's (MTOP): «Uso libre y gratuito para todo Usuario, quedando prohibido todo tipo de comercialización de los mismos». So they're free for anyone here, without a key and without buying anything. A key's answers have the same ones, beside the rest and with the same credit. What a key pays for is the service, never that data.

`at`, `radius` and `kinds` as [around a place](#whats-around), all optional: without them it answers the whole list. The answer has the same shape. One network may ask 60 times a minute.

## Errors

An error is a status, a word to act on and a sentence to read, which may change:

```json
{ "error": "bad_request", "message": "radius is a whole number from 1 to 25000", "field": "radius" }
```

| Status | `error` | What to do |
| --- | --- | --- |
| 400 | `bad_request` | Fix the question: `field` says which part |
| 401 | `key` | There's no key, or it isn't one of ours |
| 401 | `pass` | The pass ended: ask your server for another |
| 403 | `origin` | The key doesn't take questions from that page or app, or it's a server's |
| 403 | `region` | The key is for another region |
| 403 | `kind` | The key or the pass isn't for this question |
| 403 | `key_off` | The key is switched off: write to us |
| 403 | `subscription` | It ended, and its days of grace too |
| 404 | `region` | There's no such region |
| 404 | `path` | There's nothing at that address |
| 404 | `no_route` | There's no way between those places |
| 405 | `method` | A `GET` where there's a `POST`, or the other way round |
| 408 | `slow` | The body took over ten seconds to come |
| 413 | `too_large` | The body is over 8 KB; a line to look along, 128 |
| 414 | `too_large` | The address is over 2,000 characters |
| 429 | `many` | Too many in a minute: wait what `Retry-After` says, in seconds |
| 429 | `day` | The day's calls are used up: until 00:00 UTC. It says how many there were; with [auto top-up](#past-the-years-calls) there are more |
| 429 | `places` | [Too many different places](#limits) in a day: until 00:00 UTC, or write to us |
| 429 | `ground` | [Too much ground](#limits) in a day: until 00:00 UTC, or write to us |
| 429 | `quota` | The year's calls are used up: turn on [auto top-up](#past-the-years-calls) in your panel, buy more there, or wait for the next one |
| 500 | `server` | It's us. Try again later |
| 503 | `unavailable` | It can't be answered right now: try again after `Retry-After` |

Try again only after a 429, a 500 or a 503, waiting longer each time. A page reads errors like any other answer, a `403` too.

## Limits

| | A live key | A pass, or one network with a site's or an app's key |
| --- | --- | --- |
| **Calls a minute** | 300 from your server; 3,000 of all your users together | 300; a pass, its own |
| **Routes a minute** | 100 from your server; 300 of all your users together | A third of its calls |
| **Calls a year** | 1,000,000 | The key's |
| **Calls a day** | 10,000; 50,000 with [auto top-up](#past-the-years-calls) | The key's |
| **Different places a day** | 10,000 | 1,000 |
| **Ground a day, looking around** | 120,000 squares of a kilometer | 12,000 |
| **Ground a day, along lines** | 30,000 squares | 3,000 |

- A minute is any sixty seconds. A day begins at 00:00 UTC. The year is your subscription's, from the day you bought it, or renewed it, to the next.
- **A place** is what a search is about: a text typed in `addresses`, a block in `street`. Asking for it again isn't another one.
- **Ground** is what the answers show, in squares of about a kilometer: around, the ones `near` looks over as far as 5 km, and past that one for every five kilometers; along lines, the ones that the ways of `route` go through, and the line you send to `along`. A square counts once a day, however many of your users see it. Around, the day begins with 12,000, and each call to `near` adds 30 up to the limit.
- An app doesn't get near these: in our trials, one whose users drive all over the country runs out of the day's calls first. Going through a whole region in a day to copy it does, and we see it.
- One of your users who spends theirs never uses up the others'.
- What the answer lets you keep, `Cache-Control: max-age`, needn't be asked again meanwhile.
- A subscription that isn't renewed goes on for 14 days.

If what you're building needs more, write to us before it does.

### Past the year's calls

In your panel there's **auto top-up**, that you turn on and off whenever you like:

- **Off**, as every key begins, so that nobody pays for anything they didn't ask for. When the year's calls run out the key stops working: 429, `quota`, until you buy more, in packs of 10,000 at US$ 30, or your next year begins. A pack is used once the year's calls are, and what's left of it goes on into the next year.
- **On**, with a limit for each month that you set. The key goes on working and you pay US$ 30 for every 10,000 calls, each one its part, once a month. At the limit it stops until the month ends, or until you raise it. From the moment you turn it on, a day has 50,000 calls in place of 10,000.

**What isn't allowed**, whatever fits in the limits: asking for everything to copy it, lending or selling your key, offering this same service to others with its answers, and taking the credits out. What each source's own license lets you do with its data is yours all the same.

## Versions

- **The API's** is 1.0.0. New fields, kinds and turns come without notice, and move the last two numbers. What would break something you have moves the first, which is the one in the address, `/v1/`: told 60 days before, with both answering meanwhile.
- **The data's** is `version` in every answer, the day of its data: `20261221`. There's a new one every week, and nothing to do about it.

## Credits you show

Wherever your users see what comes from here, they see where it's from: each source's `credit.text`, linked to its `credit.url`. Its license asks for it, and it's the only thing it asks of you. On a map, a corner of it is the place; in an app without room, one touch away.

In Uruguay they're these; the answers say which ones each needs:

| | |
| --- | --- |
| [© OpenStreetMap contributors](https://www.openstreetmap.org/copyright) | [ODbL](https://opendatacommons.org/licenses/odbl/1-0/) |
| [Direcciones Geográficas del Uruguay, IDEuy](https://catalogodatos.gub.uy/dataset/ide-direcciones-geograficas-del-uruguay) | [Licencia de Datos Abiertos - Uruguay](https://www.gub.uy/agencia-gobierno-electronico-sociedad-informacion-conocimiento/sites/agencia-gobierno-electronico-sociedad-informacion-conocimiento/files/documentos/publicaciones/licencia_de_datos_abiertos_0.pdf) |
| [Intendencia de Montevideo (datos abiertos)](https://ckan.montevideo.gub.uy) | [Resolución 640/10](https://web.archive.org/web/20210507013603/http://www.montevideo.gub.uy/asl/sistemas/Gestar/resoluci.nsf/de053405568724cf832575ae004f0467/7adaf8ec8d70033b832576d60041760f) |
| [Ministerio de Transporte y Obras Públicas (MTOP)](https://geoportal.mtop.gub.uy) | Free for everyone, not to be sold |

Your map has its own credits besides. For the copy of the data that OpenStreetMap's license entitles you to, write to us.

## Examples

Each is one file with nothing to install, to read and to take what you need from.

### The web

[`examples/web.html`](examples/web.html), the page above.

```js
const API = "https://maps.whitebear.io/v1/uy";
const headers = { Authorization: `Bearer ${KEY}` };

async function ask(path, body) {
  const answer = await fetch(`${API}/${path}`, body
    ? { method: "POST", headers: { ...headers, "Content-Type": "application/json" }, body: JSON.stringify(body) }
    : { headers });
  const said = await answer.json();
  if (!answer.ok) throw Object.assign(new Error(said.message), said);
  return said;
}

const { results: [there] } = await ask(`addresses?q=${encodeURIComponent("Terminal Tres Cruces")}`);
const { routes: [way] } = await ask("route", { from: { lat: -34.9058, lon: -56.1913 }, to: { lat: there.lat, lon: there.lon } });
```

### iPhone

[`examples/ios.swift`](examples/ios.swift): Swift 6, iOS 15, only Foundation and Core Location.

```swift
let maps = Maps(key: "dm_live_your_key")                   // the app's bundle id goes with it by itself
let found = try await maps.addresses("Terminal Tres Cruces", near: here)
let way = try await maps.route(from: here, to: found[0].place, heading: course)
let next = way.next(from: here)                            // the step, and how many meters to it
```

### Android

[`examples/android.kt`](examples/android.kt): Kotlin, Android 7.0, nothing but the platform.

```kotlin
val maps = Maps(context, key = "dm_live_your_key")         // the app's package name goes with it by itself
val found = maps.addresses("Terminal Tres Cruces", near = here)
val way = maps.route(from = here, to = found[0].place, heading = bearing)
val next = way.next(here)                                  // the step, and how many meters to it
```

## What to count on

The data has mistakes, and streets change before it does: what the signs on the road say is what counts, and your app should say so too. Nobody here speaks for the State or for any of the sources.

Routes may be away for a while when the rest isn't (`unavailable`): an app that goes on with what it already asked for is one whose users won't notice.
