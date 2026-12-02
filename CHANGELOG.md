# Changelog

All notable changes to this project will be documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- `field_caps` action (`GET/POST /{index}/_field_caps`).
- `terms_enum` action (`POST /{index}/_terms_enum`, Elasticsearch 7.14+).
- `health_report` action (`GET /_health_report/{feature}`, Elasticsearch 8.7+).
- Integration specs for the three new actions (require a live Elasticsearch).
