# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- `get_reindex`, `list_reindex` and `cancel_reindex` on the top-level client for the reindex task management APIs (Elasticsearch 9.5+). `task_id` is required and URL-escaped.
