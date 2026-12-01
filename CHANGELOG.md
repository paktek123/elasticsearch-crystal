# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- `open_point_in_time` and `close_point_in_time` APIs (#20). `search` can now be called without an index when the body contains `pit`.

### Changed
- Transport: `DELETE` requests now forward a non-empty request body, and `POST` requests now send query parameters (previously dropped).
