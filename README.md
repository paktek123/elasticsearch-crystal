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

### Point in time (PIT) pagination

Open a PIT, page through results with `search_after`, then close it. When the body
contains `pit`, `search` is called without an index.

```
pit = client.open_point_in_time({:index => "my_index", :keep_alive => "1m"}).as(JSON::Any)
pit_id = pit["id"].as_s

body = {
  "size"  => 100,
  "query" => {"match_all" => {} of String => String},
  "pit"   => {"id" => pit_id, "keep_alive" => "1m"},
  "sort"  => [{"created_at" => "asc"}, {"_shard_doc" => "asc"}],
}
page = client.search({:body => body}).as(JSON::Any)

# next page: pass the sort values of the last hit as `search_after`
last_sort = page["hits"]["hits"].as_a.last["sort"]
body["search_after"] = last_sort
page = client.search({:body => body}).as(JSON::Any)

client.close_point_in_time({:body => {"id" => pit_id}})
```

For more example see under the `test` folder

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
