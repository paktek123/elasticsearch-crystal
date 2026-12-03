# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- `sql` namespace: `client.sql.query`, `clear_cursor`, `translate`, `get_async`, `get_async_status` and `delete_async`. Non-JSON formats (csv, txt, ...) return the raw response body String.
