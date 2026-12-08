# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Fixed

- `search` no longer puts `:q` into the URL path, and works without `:q`.

### Changed

- CI runs on GitHub Actions: it builds and format-checks on Crystal 1.22 (latest) and the minimum supported version, and runs the integration suite against Elasticsearch 8.19 and 9.5.
