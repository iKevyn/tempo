# Tempo

<img src="docs/icon.png" width="128" alt="Tempo icon">

A minimalist weather app for the macOS menu bar. Tempo ("weather" in Portuguese) shows the current temperature and condition in the menu bar and a clean popover with hourly and daily forecasts.

## Highlights

- Current conditions, hourly strip and multi-day forecast in a Liquid Glass popover.
- Uses your current location (Core Location) or any city you search for.
- Data from [Open-Meteo](https://open-meteo.com): free, **no API key** required.
- Light and dark appearance, launches at login.

## Requirements

- macOS 26 or later
- Swift 5.10 toolchain (Xcode 26 or newer)
- Location permission is optional; without it, pick a city in the popover.

## Build and run

```sh
./build.sh            # builds build/Tempo.app
./build.sh --install  # also copies it to /Applications
```

Compile only:

```sh
cd app && swift build -c release
```

Render preview PNGs without opening the app:

```sh
TEMPO_PREVIEW=/tmp/tempo TEMPO_CITY="Lisbon" app/.build/release/Tempo
```

(defaults to São Paulo when `TEMPO_CITY` is not set).

`build.sh` signs with a local self-signed identity if present (default `Kevyn Dev`, override with `SIGN_IDENTITY`), otherwise ad-hoc.

The UI is in Brazilian Portuguese.

## License

MIT, see [LICENSE](LICENSE).
