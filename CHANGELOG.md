# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added

- `make unit-test` target, run by CI on every pull request and push to master (Crystal latest and 1.0.0); it picks up every `*_test.cr` and `*_spec.cr` under `test/unit/`.
- Unit-test layer that needs no Elasticsearch cluster: `test/unit/support/fake_transport.cr` provides `Elasticsearch::Test::FakeClient`, which records the method, path, params and body of each request and returns a canned response. Run it with `make unit-test`.
- Transport: client `:headers` setting, per-request `headers` argument to `perform_request`, and per-request `:opaque_id` (sent as `X-Opaque-Id`, never in the query string) with optional `:opaque_id_prefix` setting.
- Default `User-Agent` and `x-elastic-client-meta` headers (disable the latter with `:enable_meta_header => false`).
- Header names and values containing CR or LF are rejected with `ArgumentError`.

### Fixed

- `cat.templates` puts `:name` in the URL path.
- `indices.get_mapping` no longer sends an empty `type` URL parameter.
- POST and PUT requests send `Content-Type: application/json`; Elasticsearch 8+ rejected their bodies without it.
- `search` no longer puts `:q` into the URL path, and works without `:q`.

### Changed

- `Elasticsearch::API::Common::Settings` now also allows `Bool` and `Hash(String, String)` values.
- DELETE and HEAD requests also send `Content-Type: application/json`.
- CI runs on GitHub Actions: it builds and format-checks on Crystal 1.22 (latest) and the minimum supported version, and runs the integration suite against Elasticsearch 8.19 and 9.5.
