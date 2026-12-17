![CI](https://github.com/paktek123/elasticsearch-crystal/actions/workflows/ci.yml/badge.svg?branch=master)

<a href="https://www.buymeacoffee.com/neeran" target="_blank"><img src="https://www.buymeacoffee.com/assets/img/custom_images/orange_img.png" alt="Buy Me A Coffee" style="height: auto !important;width: auto !important;" ></a>

# Elasticsearch-crystal

Elasticsearch Library for Crystal Lang. Heavily inspired by Ruby Elasticsearch Library.

## Installation

```
dependencies:
  elasticsearch-crystal:
    github: paktek123/elasticsearch-crystal
    version: ~> 0.14
```

## Usage

```
require "elasticsearch-crystal/elasticsearch/api"

client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9250})

# create an index
client.indices.create({:index => "test_index", :body => {"mappings" => {"type_1" => {} of String => String}}})
client.cat.indices

# For getting back JSON 

client.cat.indices({:format => "json"}).as(JSON::Any)
```

For more example see under the `test` folder

## Custom headers and X-Opaque-Id

Every request sends `Content-Type: application/json`, `User-Agent: elasticsearch-crystal/<VERSION> (Crystal <Crystal::VERSION>)` and `x-elastic-client-meta: es=<VERSION>,cr=<Crystal::VERSION>,t=<VERSION>`.

```crystal
client = Elasticsearch::API::Client.new({
  :host             => "localhost",
  :port             => 9200,
  :headers          => {"X-Team" => "search"},  # default headers for every request
  :opaque_id_prefix => "myapp-",                # prepended to every X-Opaque-Id
  :enable_meta_header => false,                 # optional: drop x-elastic-client-meta
})

# X-Opaque-Id per request (sent as a header, never in the query string)
client.get({:index => "idx", :id => "1", :opaque_id => "job-42"})

# Per-request headers go through the transport (precedence: defaults < client :headers < per-request headers)
client.perform_request("GET", "idx/_search", {} of String => String, nil, {"X-Trace" => "abc"}, "job-42")
```

Any header can be overridden (e.g. `User-Agent`). Header names and values containing CR or LF raise `ArgumentError`. `X-Opaque-Id` shows up in tasks and slow logs on Elasticsearch 7.x, 8.x and 9.x.

## Connection settings

The client keeps persistent (keep-alive) connections in a small pool that is safe to use from multiple fibers.

```
client = Elasticsearch::API::Client.new({
  :host            => "localhost",
  :port            => 9200,
  :pool_size       => 10,    # max concurrent connections (default 10)
  :connect_timeout => 5,     # seconds, no default (OS behaviour)
  :request_timeout => "30.5" # seconds, applies to read and write, no default
})
```

- Timeouts are given in seconds; use an `Int32` or a numeric `String` such as `"0.5"` for fractions.
- A timeout raises `IO::TimeoutError` (it is not retried).
- Override the request timeout per call; it is not sent to Elasticsearch: `client.search({:index => "logs", :request_timeout => 30})`. When no client-wide `:request_timeout` is set, such a call discards its connection afterwards, so always passing the override costs connection reuse.
- A reused connection closed by the server is discarded and idempotent requests (GET, HEAD, PUT, DELETE) are retried once on a new connection. POST is not retried by the pool, but Crystal's `HTTP::Client` itself retries once on a stale connection.
- `client.close` closes all pooled connections; the client can not be used afterwards.

## Documentation

API reference: https://paktek123.github.io/elasticsearch-crystal/

## Removed APIs

Endpoints that no longer exist in Elasticsearch 8/9 (benchmark, warmers, `optimize`, `get_aliases`, `flush_synced`, `upgrade`, `exists_type`, and others) have been removed. See [CHANGELOG.md](CHANGELOG.md) for the full list and replacements.


## Roadmap

Right now this although covers most of the Elasticsearch API, still lacks certain functionality. The next features will be driven by community demand.
- Make the repo more 'Crystal' Lang style, it follows ruby conventions or no conventions at all right now
- Code is a bit repetitive in places
- Same functionality as the Ruby Elasticsearch Library

## API coverage

See [API_COVERAGE.md](API_COVERAGE.md) for a generated report of implemented, missing and stale endpoints and params versus the official Elasticsearch specification (9.6 branch).

## Issues and Bugs

Although there is a test suite of Elasticsearch there are bound to be many bugs. Please raise an issue with steps to reproduce and any stack traces. Contributions are welcome to fix.

## Contribute

Contributions are welcome!

- Run a local Elasticsearch on port 9250: `docker run -d -p 9250:9200 -e discovery.type=single-node -e xpack.security.enabled=false docker.elastic.co/elasticsearch/elasticsearch:8.19.26`

- Run the offline unit specs (no Elasticsearch needed) with `make unit-test`

- Run the test suite interested in `crystal spec test/integration/cat/*`

- Build the API docs locally with `crystal docs src/elasticsearch/api.cr && open docs/index.html`

- Fork the repo and work on your feature in a branch

- Make a PR

### Regenerating the API coverage report

`API_COVERAGE.md` is generated, do not edit it by hand. It needs network access to download `schema.json` from `elastic/elasticsearch-specification`:

```
make api-coverage                          # branch 9.6
make api-coverage ARGS="--branch 8.19"     # another branch (writes API_COVERAGE.md; add --out FILE to write elsewhere)
make unit-test                             # offline unit spec for the diffing logic
```
