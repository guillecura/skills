# Whitebear skills

Skills for coding agents, from [Whitebear](https://whitebear.io)'s open source packages and its maps. Each one teaches the agent its
package: which import for where your code runs, the wizards for the backends, and the rules that keep keys out of the
code.

| Plugin | What the package does |
| --- | --- |
| [`direct-push`](https://whitebear.io/en/oss/direct-push) | Push notifications from your own backend, straight to APNs, FCM, Huawei Push Kit and Web Push. |
| [`direct-auth`](https://whitebear.io/en/oss/direct-auth) | Sign-in from your own backend: Apple, Google, GitHub, email codes, passwords, passkeys and guests. |
| [`exchange-rates-uy`](https://whitebear.io/en/oss/exchange-rates-uy) | Uruguay's exchange rates on your own backend: the BCU's official rate and the market's. |
| [`locale-atlas`](https://whitebear.io/en/oss/locale-atlas) | Countries, currencies and flags for the web, Swift and Android: names in ten languages and collections of countries. |
| [`direct-maps`](https://whitebear.io/en/tools/direct-maps) | Navigation for Uruguay: addresses, routes, speed cameras and closed streets. It takes a key, which comes with a [subscription](https://uymap.app/en/get-map-data). |

## Claude Code

```
/plugin marketplace add guillecura/skills
/plugin install direct-push@whitebear
/plugin install direct-maps@whitebear
```

Each plugin follows its package's latest release. To get new versions as they come out, turn on auto-update for the
`whitebear` marketplace in `/plugin` › Marketplaces, or run `/plugin marketplace update whitebear` now and then.

## Other agents

Each package puts its skill in your project itself:

```sh
npx direct-push skill                       # into .claude/skills/direct-push
npx direct-push skill --dir .agents/skills  # another agent's folder
```

Or with the [skills CLI](https://github.com/vercel-labs/skills): `npx skills add guillecura/direct-push`. The one of
`direct-maps`, that has no package, is in this repository: `npx skills add guillecura/skills --skill direct-maps`.

## Where they live

Each skill is in its package's repository, next to the code it describes (`skills/<name>/SKILL.md`); this repository
only points at them, and every day a workflow moves each plugin to its package's newest release tag. The one of
`direct-maps` is here, in `skills/direct-maps`, with the API's manual and its examples.

## License

MIT
