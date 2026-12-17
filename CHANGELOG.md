# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- HTTPS/TLS support and HTTP basic authentication (#15), needed for default Elasticsearch 8.x/9.x clusters.
  New client settings: `:scheme`, `:user`, `:password`, `:ca_file`, `:verify` and `:url`
  (e.g. `https://user:pass@host:9200`). `:host` now defaults to `localhost` and `:port` to `9200`.
- `:allow_insecure_auth` setting: configuring `:user`/`:password` (or URL credentials) with `http` raises `ArgumentError` unless it is set to `true`.
- README section "Connecting to a secured cluster".
- Unit specs for URL/header construction and an optional integration spec for secured clusters
  (`test/integration/secured`, runs when `ELASTIC_PASSWORD` is set).
- `make unit-test` target, run by CI on every pull request and push to master (Crystal latest and 1.0.0); it picks up every `*_test.cr` and `*_spec.cr` under `test/unit/`.
- Unit-test layer that needs no Elasticsearch cluster: `test/unit/support/fake_transport.cr` provides `Elasticsearch::Test::FakeClient`, which records the method, path, params and body of each request and returns a canned response. Run it with `make unit-test`.
- Transport: client `:headers` setting, per-request `headers` argument to `perform_request`, and per-request `:opaque_id` (sent as `X-Opaque-Id`, never in the query string) with optional `:opaque_id_prefix` setting.
- Default `User-Agent` and `x-elastic-client-meta` headers (disable the latter with `:enable_meta_header => false`).
- Header names and values containing CR or LF are rejected with `ArgumentError`.

### Fixed

- Docs workflow uses the same pinned `install-crystal` and `checkout` (without persisted credentials) as CI, and pins `upload-pages-artifact` v5.0.0 and `deploy-pages` v5.0.1 by commit SHA.
- `cat.templates` puts `:name` in the URL path.
- `indices.get_mapping` no longer sends an empty `type` URL parameter.
- POST and PUT requests send `Content-Type: application/json`; Elasticsearch 8+ rejected their bodies without it.
- `search` no longer puts `:q` into the URL path, and works without `:q`.

### Changed

- The client settings hash type is now `Hash(Symbol, String | Int32 | Bool | Hash(String, String))`; existing
  `{:host => ..., :port => ...}` literals keep working.
- Client `inspect`/`to_s` no longer print the settings, so credentials are not leaked.
- `Elasticsearch::API::Common::Settings` now also allows `Bool` and `Hash(String, String)` values.
- DELETE and HEAD requests also send `Content-Type: application/json`.
- API coverage report (`scripts/api_coverage_lib.cr`) now includes query params inherited through `inherits` and those of `attachedBehaviors` (such as `CommonQueryParameters`), removing false "Query in client, not in spec" entries (e.g. `help` and `v` on cat endpoints); `API_COVERAGE.md` regenerated.
- CI integration matrix now runs Elasticsearch 8.19.26, 9.5.7 and 9.6.0; `scripts/api_coverage.cr` defaults to the 9.6 specification branch.
- CI runs on GitHub Actions: it builds and format-checks on Crystal 1.22 (latest) and the minimum supported version, and runs the integration suite against Elasticsearch 8.19 and 9.5.

### Removed

**BREAKING:** removes public methods (list below). The next release must be a minor version bump.

APIs that no longer exist in Elasticsearch 8/9 have been removed:

- `benchmark`, `abort_benchmark`, `list_benchmarks` (never GA). No replacement.
- `count_percolate` (removed in 6.0). No replacement.
- `indices.delete_mapping` (removed in 2.0). No replacement.
- `indices.put_warmer`, `indices.get_warmer`, `indices.delete_warmer` (removed in 5.0). No replacement.
- `indices.optimize` (removed in 5.0). Use `indices.forcemerge`.
- `indices.status` (removed in 2.0). Use `indices.stats` or `indices.recovery`.
- `indices.seal` (removed in 6.0). No replacement.
- `indices.snapshot_index` (removed in 2.0). No replacement.
- `indices.flush_synced` (removed in 8.0). Use `indices.flush`.
- `indices.upgrade` (removed in 8.0). No replacement.
- `indices.exists_type` (removed in 8.0). No replacement.
- `indices.get_aliases`: the per-index `/{index}/_aliases` route is gone and is not in the 8/9 spec. Use `indices.get_alias`.
- `nodes.shutdown` (removed in 2.0; Elasticsearch now has a separate node shutdown API). No replacement.
