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

## Documentation

API reference: https://paktek123.github.io/elasticsearch-crystal/

## Roadmap

Right now this although covers most of the Elasticsearch API, still lacks certain functionality. The next features will be driven by community demand.
- Make the repo more 'Crystal' Lang style, it follows ruby conventions or no conventions at all right now
- Code is a bit repetitive in places
- Same functionality as the Ruby Elasticsearch Library

## API coverage

See [API_COVERAGE.md](API_COVERAGE.md) for a generated report of implemented, missing and stale endpoints and params versus the official Elasticsearch specification (9.5 branch).

## Issues and Bugs

Although there is a test suite of Elasticsearch there are bound to be many bugs. Please raise an issue with steps to reproduce and any stack traces. Contributions are welcome to fix.

## Contribute

Contributions are welcome!

- Run a local Elasticsearch on port 9250: `docker run -d -p 9250:9200 -e discovery.type=single-node -e xpack.security.enabled=false docker.elastic.co/elasticsearch/elasticsearch:8.19.25`

- Run the test suite interested in `crystal spec test/integration/cat/*`

- Build the API docs locally with `crystal docs src/elasticsearch/api.cr && open docs/index.html`

- Fork the repo and work on your feature in a branch

- Make a PR

### Regenerating the API coverage report

`API_COVERAGE.md` is generated, do not edit it by hand. It needs network access to download `schema.json` from `elastic/elasticsearch-specification`:

```
make api-coverage                          # branch 9.5
make api-coverage ARGS="--branch 8.19"     # another branch (writes API_COVERAGE.md; add --out FILE to write elsewhere)
make unit-test                             # offline unit spec for the diffing logic
```
