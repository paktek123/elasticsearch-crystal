![Travis](https://travis-ci.org/paktek123/elasticsearch-crystal.svg?branch=master) 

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

## Per-request options

`with_options` returns a lightweight child client that shares the parent's settings (host/port) and applies the given options to every request, including those made through its namespaces. Child headers are merged over the parent's headers, and the parent is never modified.

```
client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200})

child = client.with_options(
  headers: {"X-Team" => "search"},
  request_timeout: 5,          # seconds (or a Time::Span); applies to connect and read
  opaque_id: "req-42",         # sent as X-Opaque-Id
  api_key: "base64-api-key",   # sent as "Authorization: ApiKey ..."
  ignore: [404]                # recorded in child.options.ignore
)

child.indices.create({:index => "test_index"})
child.cat.health
child.with_options(headers: {"X-Team" => "ops"}) # further children merge over this one
client.cat.health                                # unchanged: no extra headers or timeout
```

## Roadmap

Right now this although covers most of the Elasticsearch API, still lacks certain functionality. The next features will be driven by community demand.
- Make the repo more 'Crystal' Lang style, it follows ruby conventions or no conventions at all right now
- Code is a bit repetitive in places
- Same functionality as the Ruby Elasticsearch Library

## Issues and Bugs

Although there is a test suite of Elasticsearch there are bound to be many bugs. Please raise an issue with steps to reproduce and any stack traces. Contributions are welcome to fix.

## Contribute

Contributions are welcome!

- Run a local Elasticsearch on port 9250: `docker run -d -p 9250:9200 elasticsearch:5.2`

- Run the test suite interested in `crystal spec test/integation/cat/*`

- Fork the repo and work on your feature in a branch

- Make a PR
