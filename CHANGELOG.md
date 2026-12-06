# Changelog

All notable changes to this project are documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- Opt-in typed responses (first slice): `Elasticsearch::Types::SearchResponse(T)`, `GetResponse(T)`, `IndexResponse`, `CountResponse` and `BulkResponse` (`JSON::Serializable`, unknown fields tolerated), with `search_as`, `get_as`, `index_as`, `count_as` and `bulk_as` client methods. Existing return types are unchanged.
