# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added

- Unit-test layer that needs no Elasticsearch cluster: `test/unit/support/fake_transport.cr` provides `Elasticsearch::Test::FakeClient`, which records the method, path, params and body of each request and returns a canned response. Run it with `make unit-test`.
### Fixed

- `cat.templates` puts `:name` in the URL path.
- `indices.get_mapping` no longer sends an empty `type` URL parameter.
- POST and PUT requests send `Content-Type: application/json`; Elasticsearch 8+ rejected their bodies without it.
- `search` no longer puts `:q` into the URL path, and works without `:q`.

### Changed

- CI runs on GitHub Actions: it builds and format-checks on Crystal 1.22 (latest) and the minimum supported version, and runs the integration suite against Elasticsearch 8.19 and 9.5.
