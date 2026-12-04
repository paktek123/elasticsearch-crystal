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

## Bulk helper

`Elasticsearch::Helpers::BulkIndexer` builds the NDJSON `_bulk` body, sends it in chunks and inspects per-item results.

```crystal
actions = docs.map_with_index do |doc, i|
  Elasticsearch::Helpers::BulkAction.new("index", id: i.to_s, source: doc)
end

indexer = Elasticsearch::Helpers::BulkIndexer.new(client, index: "my_index", refresh: "true")
result = indexer.run(actions) # => BulkResult(success_count, errors)
```

Options: `chunk_size` (500 actions), `max_chunk_bytes` (100 MB), `refresh`, `pipeline`, `raise_on_error` (true; raises `BulkIndexError` carrying `errors`, otherwise failed items are returned in `result.errors`), `max_retries` (0) with `initial_backoff` (2s) and `max_backoff` (600s) for items rejected with HTTP 429, and `flush_interval` for `indexer.consume(channel)`, which reads a `Channel(BulkAction)` until it is closed and flushes partial chunks after the interval. Ops are `index`, `create`, `update` (source is e.g. `{"doc" => {...}}`) and `delete` (no source). Actions are processed sequentially; there are no parallel workers.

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
