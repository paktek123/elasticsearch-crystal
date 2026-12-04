# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- Added bulk helper (`Elasticsearch::Helpers::BulkIndexer`) with chunking by count and bytes, per-item error reporting and 429 retry with exponential backoff.
