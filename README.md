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

- Timeouts are given in seconds. Because settings are a `Hash(Symbol, String | Int32)`, use an `Int32` or a numeric `String` such as `"0.5"` for fractions.
- A timeout raises `IO::TimeoutError` (it is not retried).
- Override the request timeout per call; it is not sent to Elasticsearch as a query parameter: `client.search({:index => "logs", :request_timeout => 30})`
- A pooled connection that was closed by the server is discarded and the request is retried once on a new connection.
- `client.close` closes all pooled connections; the client can not be used afterwards.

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
