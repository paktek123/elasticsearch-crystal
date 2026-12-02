# Changelog

All notable changes to this project are documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- Persistent, fiber-safe `HTTP::Client` connection pool (`Elasticsearch::Transport::Pool`), size set with the `:pool_size` setting (default 10).
- `:connect_timeout` and `:request_timeout` settings, plus a per-request `:request_timeout` option that is not sent to Elasticsearch. Timeouts raise `IO::TimeoutError`.
- `Client#close` closes pooled connections.

### Changed
- Requests are no longer opened with a new TCP connection each time; a broken pooled connection is discarded and the request retried once.
