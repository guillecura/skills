---
name: direct-maps
description: Put navigation for Uruguay in an app, a site or a server with the direct-maps API (maps.whitebear.io), addresses and places as they're typed, routes with turns, lanes and speed limits that go around closed streets, and the speed cameras, tolls, street markets, roadworks, fuel stations and chargers on the way. iPhone, Android, web and any backend, over HTTP, nothing to install. Use when the user needs routing, turn by turn navigation, geocoding or autocomplete of Uruguayan addresses, or road alerts in Uruguay. It takes a key, which comes with a subscription.
---

# direct-maps

An HTTP API, JSON in and out: `https://maps.whitebear.io/v1/uy`. The whole manual is [references/api.md](references/api.md)
(and https://whitebear.io/en/tools/direct-maps/docs): read the section you need there before writing code. There are three
files to copy instead of writing them again: [examples/ios.swift](examples/ios.swift), [examples/android.kt](examples/android.kt)
and [examples/web.html](examples/web.html), a whole navigation page.

## First, the key

Nothing answers without one, but `GET /v1/uy/open` (the national roads' speed cameras and works). Look for it in the
project's environment as `DIRECT_MAPS_KEY`.

- **There's none:** stop and tell the user. A key comes with a subscription, at https://uymap.app/get-map-data; once they
  have it, both keys are made and looked after at https://maps.whitebear.io/dashboard. Don't make up answers to go on
  without it, and don't look for another service in its place unless they ask.
- **`dm_test_…`** is for building: 60 calls a minute, 1,000 a day, none of them counted in the plan, and in a browser only from
  `localhost`. **`dm_live_…`** is what the users' app uses.
- Never in the repository, in a log, in the address of a call nor in the chat: it's in the environment, in a secret, or in
  the build's own settings. It goes in a header: `Authorization: Bearer <key>`.
- The live key lets in by itself each site, app and server that uses it, and mails its owner when there's a new one. Tell
  them they'll get that mail after the first run.

## Where the calls come from

| | |
| --- | --- |
| **An iPhone or Android app** | From the app itself. Copy the example: it sends `X-App-Id` with the bundle or package id, and has the types, the errors and `next()`, how far to the next turn |
| **A page** | From the browser. The key is there for whoever looks; when that matters, the server asks `POST /pass` for a pass of some minutes for each user and the page uses it as its key |
| **A server** | With the key alone. For what isn't in front of somebody: an ETA, a delivery's order, addresses in bulk of the user's own |

## The questions

| | |
| --- | --- |
| `GET /addresses?q=&near=` | What's typed, made a place: a door, a corner (`Canelones y Ejido`), a kilometer (`Ruta 5 km 81`), a town |
| `POST /route` | `{ from, to, via?, avoid?, alternatives?, language, when? }`: the line, its steps with the sentence to show or say, lanes, limits, and what's on the way in `lists` |
| `GET /near?at=&radius=&kinds=` | Cameras, tolls, closed streets, works, stations and chargers round a point |
| `POST /along` | The same along a line the app already has |

## A navigation screen, step by step

1. **Search.** From three letters on, 250 ms after the last one, with `near` set to where the user is, and the call before
   cancelled. Show `text` and, under it, `town`. When `exact` is false the door isn't known: `text` has the nearest one's.
2. **Route.** `from.heading` is the way the car points, or it may begin with a U-turn. `language` is the user's (`es`, `en`,
   `pt`, `de`). `line` is a polyline of **six** decimals: a decoder made for Google's five draws it in the wrong place.
3. **Follow it on the device.** The line and its steps are all it takes: no call while the car is on the way. `next()` in the
   examples gives the step and the meters to it. `lanes` are from left to right, with `take` on the ones to be in.
4. **Another way only when it left this one:** more than 40 m off for a few seconds. One call, with the new `heading`, and
   none more until it answers.
5. **Alerts** are in the route's `lists`, with `meters` along it: say each once, some 300 m before. A closed street's `on`
   already says whether it's closed at that time.
6. **The map.** The API draws none: MapLibre with OpenFreeMap is free and is what the web example uses.
7. **Around the map**, `near` when it stops moving, not while it moves. What `Cache-Control` lets be kept isn't asked again.

## Rules

- **Credits.** Where the data is seen, each list's `credit.text` is seen, linked to its `credit.url`. It isn't optional: the
  sources' licenses ask for it.
- **What isn't known is absent or null.** Most streets have no `limit`: show none, never a guess.
- **Signs on the road come first.** The data has mistakes; the app says so somewhere.
- **Try again** only after a 429, a 500 or a 503, after `Retry-After` and longer each time. A 403 `origin` is a place the owner
  took out in their panel, a 429 `quota` is the year's calls used up: tell the user, don't retry.
- **Calls are counted**, a million a year. A trip in the web example takes some 20 on a phone, three out of four of them from
  typing: the wait and the cancelling in step 1 are what they save the most with.
- **Not allowed:** asking for everything to keep a copy, sharing the key, or offering this same service with its answers.

## See that it works

```sh
curl -s -G https://maps.whitebear.io/v1/uy/addresses -H "Authorization: Bearer $DIRECT_MAPS_KEY" \
  --data-urlencode "q=18 de Julio 1360, Montevideo"
# {"version":"…","results":[{"kind":"address","text":"Avenida 18 de Julio 1360","town":"Montevideo",…
```

A 401 is a key that isn't one; with the test key, a page has to be at `localhost`.
