# Changelog

All notable changes to this project are documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Changed
- `Elasticsearch::API::Client` now builds its namespace clients (`cat`, `cluster`, `indices`, `ingest`, `nodes`, `snapshot`, `tasks`) eagerly in `initialize` instead of lazily memoizing them.
- Settings are copied (`dup`) on construction and are no longer mutated afterwards. `Client#settings` is now read-only (the `settings=` setter was removed).

### Fixed
- A single client can now be shared across fibers running in parallel (e.g. `Fiber::ExecutionContext::Parallel`, Crystal 1.22+) without racing on lazy namespace client initialisation (#123).

### Added
- Unit specs under `test/unit/` covering shared-client behaviour, including a concurrent spec for `-Dpreview_mt -Dexecution_context`.
