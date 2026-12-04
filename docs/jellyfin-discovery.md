# Jellyfin discovery additions — setup

This fork adds a Netflix-style discovery layer for Jellyfin servers. Everything
is driven by standard Jellyfin plugins and per-user settings stored on the
server; nothing is specific to one household.

## What you get

- **Home rows from the server** — the Home Screen Sections plugin decides the
  rows, their order and their names; each user can override them.
- **Library tabs** — every movie/TV library gets a Recommended tab with rows
  the user can reorder or hide (*Customize rows*), and an optional Explore tab.
  *What to explore* sets a library to explore chosen TMDB genres, or anime
  (AniList / MyAnimeList).
- **Library icons** — Settings → Manage Libraries → ⋮ → Icon, or name only.
- **More Like This, actor pages** — TMDB's full lists, not just the library.
  Titles in the library play; the rest open with a request button.
- **What's next** — when a film's or a last episode's end credits start, a
  button offers suggestions (Watch now / Download, kept apart). After the end,
  a What's next page. Nothing plays by itself.
- **Requestable Upcoming Movies** — films Radarr is waiting for show as
  requested; other upcoming films can be requested from the row.

Settings → *Discovery & What's next* controls the card, its timing, how many
suggestions it shows, whether Download titles are included, the Upcoming row
and the badge wording.

## Server plugins

Install from the Jellyfin dashboard (Plugins → Catalog). Home Screen Sections
and Collection Sections come from `https://www.iamparadox.dev/jellyfin/plugins/manifest.json`.

| Plugin | Needed for | Notes |
|---|---|---|
| Home Screen Sections (+ File Transformation, Plugin Pages) | Home rows | Enable the plugin, set default sections in its settings, and switch it on per user. Connect Radarr/Sonarr for the Upcoming rows and Seerr for Discover rows. |
| Collection Sections | A row for any collection (e.g. Christmas) | Add a section per collection, then enable it in Home Screen Sections' section list. |
| Intro Skipper | Skip intro, and the What's next card | Credits markers decide when the card can appear. |

## Sonarr and Radarr

In each, add a Jellyfin connection (Settings → Connect → Emby / Jellyfin) with
*On Import* and *Update Library* on. Jellyfin then picks up a finished
download within moments, so a title moves from Download / Waiting to Watch now
on its own instead of after the next library scan.

## Request services (in the app)

Connect one under Settings → Services:

- **Seerr / Jellyseerr** — Explore, request buttons, Upcoming, More Like This,
  actor filmographies.
- **HolyArrs** — preferred when connected: Explore rows, Top 10 per streaming
  service, themed lists, title pages and requests. Sign in with a personal API
  key, a HolyArrs password, or Jellyfin (if HolyArrs allows it).
- **AniList / MyAnimeList** — the Explore tab of anime libraries.

## Where settings live

- Row order and Explore choices per library: the user's Jellyfin display
  preferences (`plezy-library-rows`), so every device shows the same.
- Library icons: display preferences `plezy-library-icons`.
- Card, Upcoming and badge settings: per device.
