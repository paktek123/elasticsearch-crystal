# Changelog

All notable changes to this project are documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- Transport: client `:headers` setting, per-request `headers` argument to `perform_request`, and per-request `:opaque_id` (sent as `X-Opaque-Id`, never in the query string) with optional `:opaque_id_prefix` setting.
- Default `User-Agent` and `x-elastic-client-meta` headers (disable the latter with `:enable_meta_header => false`).
- Header names and values containing CR or LF are rejected with `ArgumentError`.

### Changed
- `Elasticsearch::API::Common::Settings` now also allows `Bool` and `Hash(String, String)` values.
- All HTTP methods now send `Content-Type: application/json` (previously only GET).
