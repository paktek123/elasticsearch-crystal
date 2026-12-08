# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- `with_options(headers:, request_timeout:, ignore:, opaque_id:, api_key:)` returns a lightweight child client that shares the parent's settings, merges child headers over the parent's, and applies the options to every namespace (#125).
- `Common::RequestOptions` struct and `Common::Client#options`.
