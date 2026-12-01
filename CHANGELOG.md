# Changelog

All notable changes to this project will be documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- Composable index template APIs: `indices.put_index_template`, `get_index_template`, `delete_index_template`, `exists_index_template`, `simulate_index_template`, `simulate_template` (#25).

### Changed
- `PUT` and `POST` requests now send URL query parameters and a `Content-Type: application/json` header.

### Deprecated
- Legacy `indices.put_template` family (`/_template`) is deprecated by Elasticsearch in favour of composable templates.
