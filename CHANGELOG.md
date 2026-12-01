# Changelog

All notable changes to this project are documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- `:api_key`, `:api_key_id` + `:api_key`, `:bearer_token` and `:cloud_id` authentication settings. Conflicting options raise `ArgumentError`; Cloud IDs always use https (#16).
