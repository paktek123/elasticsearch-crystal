# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added

- Test harness: `ELASTICSEARCH_URL` configuration, `Elasticsearch::Test.client` shared helper, `wait_for_cluster` before the suite, `wipe_cluster` after each spec and `es_version` / `skip_unless_es` version gates (#65)
