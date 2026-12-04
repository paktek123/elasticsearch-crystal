# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added

- Unit-test layer that needs no Elasticsearch cluster: `test/unit/support/fake_transport.cr` provides `Elasticsearch::Test::FakeClient`, which records the method, path, params and body of each request and returns a canned response. Run it with `make unit-test`.
