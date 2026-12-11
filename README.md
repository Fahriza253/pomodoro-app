# Pomodoro App

Local-first focus timer: Pomodoro and Flexible sessions, tagged by context, with Statistic and Timeline.

Android is the v1.0 release target. iOS builds run, but Focus mode and background notifications are weaker there. Desktop and web are not first-class targets in this release.

## Pillars

| Pillar | Role |
| --- | --- |
| Timer | Pomodoro (structured focus and rest cycles) and Flexible (open-ended sessions with interval reminders) |
| Tag | Context labels (Study, Work), each with its own timer presets per mode |
| Statistic | Session count and total duration, grouped by period |
| Timeline | Chronological session history, organized by date |

## Features

- Pomodoro and Flexible timers in one app.
- Per-Tag presets instead of one global timer setting.
- Focus mode on Android: Strict, Whitelist, and Loose.
- Offline-first: the timer and stored data work without a network connection.

## Known limitations (v1.0)

- Manual backfill of past sessions is not supported yet. See the [CHANGELOG](CHANGELOG.md).
- iOS support is secondary and best-effort compared with Android.

## Getting started

For build and run instructions, see the [build guide](docs/HOW_TO.md).

## Privacy

Sessions, tags, and settings stay on the device. This release has no account system, no required network connection, and no telemetry. On Android, Usage Access is optional and needed only for Strict or Whitelist Focus mode. Local data is not encrypted at rest.

## License

Released under the [MIT](LICENSE) license. Copyright (c) 2026 Dafa Fawaz.