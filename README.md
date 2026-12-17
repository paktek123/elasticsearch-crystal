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

## Connecting to a secured cluster

Since Elasticsearch 8.0 security is enabled by default: a fresh cluster serves HTTPS with a self-signed CA and requires authentication (Elastic Cloud works the same way). Use the following settings:

| Setting     | Description                                                              | Default     |
|-------------|--------------------------------------------------------------------------|-------------|
| `:url`      | Full URL, e.g. `https://user:pass@host:9200` (explicit settings win)      |             |
| `:scheme`   | `"http"` or `"https"`                                                    | `"http"`    |
| `:host`     | Hostname                                                                 | `"localhost"` |
| `:port`     | Port                                                                     | `9200`      |
| `:user`     | Username for HTTP basic authentication                                   |             |
| `:password` | Password for HTTP basic authentication                                   |             |
| `:ca_file`  | Path to a CA certificate (e.g. `http_ca.crt` of a default ES 8/9 install) |             |
| `:verify`   | Verify the server certificate (`true`/`false`)                           | `true`      |
| `:allow_insecure_auth` | Allow credentials over plain `http` (development only)         | `false`     |

Credentials are refused with `http` (they would travel in cleartext) unless `:allow_insecure_auth => true` is set. `:ca_file` is trusted in addition to the system CA store, it does not replace it.

```crystal
require "elasticsearch-crystal/elasticsearch/api"

# Trust the cluster CA (recommended)
client = Elasticsearch::API::Client.new({
  :scheme   => "https",
  :host     => "localhost",
  :port     => 9200,
  :user     => "elastic",
  :password => ENV["ELASTIC_PASSWORD"],
  :ca_file  => "/path/to/http_ca.crt",
})

# Or use a URL
client = Elasticsearch::API::Client.new({:url => "https://elastic:#{ENV["ELASTIC_PASSWORD"]}@localhost:9200", :ca_file => "/path/to/http_ca.crt"})

# Development only: skip certificate verification
client = Elasticsearch::API::Client.new({:url => "https://localhost:9200", :user => "elastic", :password => "...", :verify => false})
```

Passwords are never included in `inspect`/`to_s` output of the client or in exceptions raised by it. Note that a password embedded in `:url` must be URL-encoded. API key, bearer token and Cloud ID authentication are not supported yet.

Supported with Elasticsearch 7.x (secured), 8.x and 9.x.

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
