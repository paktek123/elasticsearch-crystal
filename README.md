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

## Vector search

Create an index with a `dense_vector` mapping, index some documents and run a kNN search:

```
client.indices.create({:index => "vectors", :body => {
  "mappings" => {"properties" => {
    "vec" => {"type" => "dense_vector", "dims" => 3, "index" => true, "similarity" => "cosine"}
  }}
}})

client.search({:index => "vectors", :body => {
  "knn" => {"field" => "vec", "query_vector" => [0.1, 0.9, 0.0], "k" => 1, "num_candidates" => 10}
}})

# ES >= 8.16 / 9.x: the same query as a retriever
client.search({:index => "vectors", :body => {
  "retriever" => {"knn" => {"field" => "vec", "query_vector" => [0.1, 0.9, 0.0], "k" => 1, "num_candidates" => 10}}
}})
```

Note: the standalone `_knn_search` endpoint was removed in Elasticsearch 9.0 and is not supported; use the `knn` option or a `retriever` of `_search`. `semantic_text` examples will be added once the inference APIs are supported (#47).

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
