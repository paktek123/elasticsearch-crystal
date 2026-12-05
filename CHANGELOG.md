# Changelog

All notable changes to this project will be documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- `license` namespace: `get`, `post`, `delete`, `get_basic_status`, `get_trial_status`, `post_start_basic`, `post_start_trial`.
- `xpack` namespace: `info`, `usage`.

### Fixed
- Query parameters are now sent on `POST` and `PUT` requests.
