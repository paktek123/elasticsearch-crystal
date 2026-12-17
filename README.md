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

## Authentication

Credentials are sent in the `Authorization` header. Only one auth option can be set at a time, otherwise an `ArgumentError` is raised.

```crystal
# API key (already encoded, as returned by Elasticsearch)
client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200, :api_key => "VnVhQ2ZHY0JDZGJrUW0tZTVhT3g6dWkybHAyYXhUTm1zeWFrdzl0dk5udw=="})

# API key id and key; the client base64-encodes "id:api_key"
client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200, :api_key_id => "VuaCfGcBCdbkQm-e5aOx", :api_key => "ui2lp2axTNmsyakw9tvNnw"})

# Bearer token (service account or OAuth token)
client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200, :bearer_token => "my-token"})

# Elastic Cloud ID: host and port are decoded from it and https is always used.
# Do not combine with :host.
client = Elasticsearch::API::Client.new({:cloud_id => "name:YmFyLmNsb3VkLmVzLmlvJGFiYzEyMyQ0NTY3ODk="})
```

A port in the Cloud ID (`host:9243$es_uuid$kibana_uuid`) is honoured, otherwise 443 is used. Combine `:cloud_id` with `:api_key` for Elastic Cloud.

When credentials are set the client uses https by default (`:scheme => "https"`). Sending them over plain http raises `ArgumentError` unless you set `:scheme => "http"` and `:allow_insecure_auth => true` explicitly. `inspect` and `to_s` on a client redact `:api_key` and `:bearer_token`.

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
