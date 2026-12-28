---
name: direct-maps
description: Put navigation for Uruguay in an app, a site or a server with the direct-maps API (maps.whitebear.io), addresses and places as they're typed, routes with stops, turns, lanes and speed limits that go around closed streets, and the speed cameras, tolls, street markets, roadworks, fuel stations and chargers on the way. iPhone, Android, web and any backend, over HTTP, nothing to install. Use when the user needs routing, turn by turn navigation, geocoding or autocomplete of Uruguayan addresses, or road alerts in Uruguay. It takes a key, which comes with a subscription.
---

# direct-maps

An HTTP API, JSON in and out: `https://maps.whitebear.io/v1/uy`. The whole manual is [references/api.md](references/api.md)
(and https://whitebear.io/en/tools/direct-maps/docs): read the section you need there before writing code. There are three
files to copy instead of writing them again: [examples/ios.swift](examples/ios.swift), [examples/android.kt](examples/android.kt)
and [examples/web.html](examples/web.html), a whole navigation page: search, route, stops, driving, cameras ahead, reports and another way.

## First, the key

Nothing answers without one, but `GET /v1/uy/open` (the national roads' speed cameras and works). Look for it in the
project's environment as `DIRECT_MAPS_KEY`.

- **There's none:** stop and tell the user. A key comes with a subscription, at https://uymap.app/get-map-data; once they
  have it, both keys are made and looked after at https://maps.whitebear.io/dashboard. Don't make up answers to go on
  without it, and don't look for another service in its place unless they ask.
- **`dm_test_…`** is for building: 60 calls a minute, 1,000 a day, none of them counted in the plan, and in a browser only from
  `localhost` (or `127.0.0.1`). **`dm_live_…`** is what the users' app uses.
- Never in the repository, in a log, in the address of a call nor in the chat: it's in the environment, in a secret, or in
  the build's own settings. It goes in a header: `Authorization: Bearer <key>`.
- The live key lets in by itself each site, app and server that uses it, twenty at most, and mails its owner when there's a new
  one. Tell them they'll get that mail after the first run, and that whoever isn't theirs is taken out in their panel.

## Where the calls come from

| | |
| --- | --- |
| **An iPhone or Android app** | From the app itself. Copy the example: it sends `X-App-Id` with the bundle or package id, and has the types, the errors, `next()`, how far to the next turn, and `left()`, the stops it hasn't got to. In another stack (Flutter, React Native) send that header yourself: without it the owner sees the networks of their users in place of the app |
| **A page** | From the browser. The key is there for whoever looks: fine to build with, at `localhost`, where your own little server puts it in the page from the environment. On a real site with a server, the key stays in the server's environment and each user's page gets a pass (below) |
| **A server** | With the key alone. For what isn't in front of somebody: an ETA, a delivery's order, addresses in bulk of the user's own |

**A pass**, from the server: `POST /pass` with the key and `{ "origin": "https://app.example.com", "minutes": 15, "kinds": ["addresses", "route", "near"] }`
answers `{ pass, until }`. With the test key, `origin` may be `http://localhost:3000`. Give them only to whoever is signed in: the manual has
the route for a server. The page uses it as its key; a 401 with `error: "pass"` means it ended: get another. `kinds` are some of
`addresses`, `route`, `near`, `along`, `street`, `reports`, `traffic`. Asking for one counts as a call.

## The questions

| | |
| --- | --- |
| `GET /addresses?q=&near=` | What's typed, made a place: a door, a corner (`Canelones y Ejido`), a kilometer (`Ruta 1 km 80`), a town |
| `POST /route` | `{ from, to, stops?, order?, add?, via?, avoid?, alternatives?, language, when? }`: the line, its steps with the sentence to show or say, lanes, limits, and what's on the way in `lists`; with stops, its `legs` |
| `GET /near?at=&radius=&kinds=` | What's round a point: `radar` (speed cameras), `toll`, `closed` (streets), `works`, `fuel`, `charger` |
| `POST /along` | The same along a line the app already has: `{ line, kinds?, when? }` |
| `GET /reports?at=&radius=` | What people on the road say is there right now: `police`, `mobileCamera`, `accident`, `hazard`, `closure`, `works`. `near` doesn't have it |
| `POST /reports` | `{ kind, at: { lat, lon }, once }` to report; `{ report, there }` to say that one is still there or gone |
| `GET /traffic?at=&radius=` | How fast the main streets went in the last whole hour, and usually. **An empty list is normal**: there's no data yet |

A place in a query is `lat,lon`, latitude first: `at=-34.9058,-56.1913`. In a body, `{ "lat": …, "lon": … }`. An error is
`{ error, message, field? }`: act on `error`, never on `message`, whose words change. An item keeps its `id` from one answer to the next.

## A navigation screen, step by step

1. **Search.** Once there's a word of three letters (`18 de` finds nothing), 250 ms after the last one, with `near` set to where the
   user is, and the call before cancelled. Show `text` and, under it, `town`. When `exact` is false the door isn't known: `text` has
   the nearest one's.
2. **Route.** `from.heading` is the way the car points, 0 to 360, or it may begin with a U-turn; leave it out when it isn't known (a
   browser says `null`, an iPhone -1). It goes around closed streets, unless the destination is on one: then `lists` says so. `language` is the user's (`es`, `en`, `pt`, `de`; any other gets Spanish). `line` is a polyline of
   **six** decimals: a decoder made for Google's five draws it in the wrong place.
3. **Follow it on the device.** The line and its steps are all it takes: no call while the car is on the way. Copy `next()` from the
   example of your platform (for the web, also in the manual): it gives the step, the meters to it, `off`, how far from the way, and `at`,
   how far along. Give it back its last `at`, or a street the way goes by twice confuses it. `lanes` are from left to right, with
   `take` on the ones to be in.
4. **Another way only when it left this one:** more than 40 m `off` for a few seconds. One call, with the new `heading`, and
   none more until it answers nor in the next half a minute: a car park may be over 40 m from any street. It got there when the next
   step is `arrive` and under some 25 m away: stop following. A place in `via` has no step of its own: look at how far it is.
5. **Stops.** Up to 8 places in `stops`, in one question and one route. Each has its leg in `legs`, in the order they're gone to: `place` says
   which, by its name in the question (`stops.0`, `add`, `to`), and `steps`, its part of the route's. For a delivery round, `order: "best"`.
   To add one to a trip, the ones it has in `stops` and the new one in `add`: it's put where it takes the least time, that may be after `to`;
   take the trip's places from `legs` from then on. Every leg ends with an `arrive`: only the last one of the route ends the trip. When another
   way is asked for, send the stops that are left. A 404 `no_route` says in `field` which one nobody gets to.
6. **Alerts** are in the route's `lists`, with every kind together: take `kind === "radar"`, and warn once when `item.meters - at` is under
   300. Two lists may have the same camera, each as its source knows it: of two within 75 m, one alert, from the one that says its
   `limit`. Which way a camera looks isn't said: on a road of two ways it comes in both; and one the way
   goes by twice is there once, at the first, or once in each leg. Only the streets that are closed then are there.
7. **Reports**, if the app shows them: ask every minute or two while driving. One with `confirmed: false` was said by one person: show it
   apart, and don't say it out loud. `seen` is when somebody last said so, to the minute; `until`, when it goes by itself. To report, one
   touch: `once` is a new random id for each touch; when no answer comes, send the same again, with the same id and the place of the touch.
   A 201 is a new one; a 200, one there was within 50 m, that yours confirms when it's somebody else's. Nobody takes theirs back alone:
   five who say `there: false` end one. **Put the `report` that comes back in your list
   yourself**: the list is kept 30 seconds. Ask «is it still there?» only of who has just gone by it. Each person counts by their network,
   so let the phone or the page ask, not the server: 10 reports an hour each, then a 429 `reports`. While building, what the test key reports
   is seen by that key alone, and never comes `confirmed`: one computer is one person.
8. **The map.** The API draws none: MapLibre with OpenFreeMap is free and is what the web example uses.
9. **Around the map**, `near` when it stops moving, and never while driving: a map that follows the car stops all the time. What
   `Cache-Control` lets be kept isn't asked again.

## Rules

- **Credits.** Where the data is seen, so is whose it is: every one of the answer's `credits` (addresses and routes) and each list's
  `credit`, its `text` linked to its `url`. In a corner of the map, clear of the map's own, or right under it; in an app without room, one
  touch away. It isn't optional: the sources' licenses ask for it.
- **What isn't known is absent or null.** Where a route's `limits` say `null`, no limit is known: show none, never a guess.
- **Signs on the road come first.** The data has mistakes; the app says so somewhere.
- **Try again** only after a 429 `many`, a 500 or a 503, after `Retry-After` and longer each time. A 429 `day`, `places` or `ground` is
  over at 00:00 UTC. A 403 `origin` is a site, app or server that the owner took out in their panel, a list that's full, or a page on
  `localhost` with the live key; a 429 `quota` is the year's calls used up. Tell the user, don't retry.
- **Calls are counted**, a million a year. A trip in the web example takes some 20 on a phone, three out of four of them from
  typing: the wait in step 1 is what saves the most. One that was cancelled may have counted.
- **Not allowed:** asking for everything to keep a copy, sharing the key, offering this same service with its answers, or reporting what
  a person hasn't just seen: never from a program, a test or another service's data with the live key. It switches the key off.

## See that it works

```sh
curl -s -G https://maps.whitebear.io/v1/uy/addresses -H "Authorization: Bearer $DIRECT_MAPS_KEY" \
  --data-urlencode "q=18 de Julio 1360, Montevideo"
# {"version":"…","results":[{"kind":"address","text":"Avenida 18 de Julio 1360","town":"Montevideo",…
```

A 401 `key` is a key that isn't one; a 401 `pass`, a pass that ended. With the test key, a page has to be at `localhost`.
