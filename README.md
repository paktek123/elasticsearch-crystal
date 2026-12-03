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

## API namespaces

Besides the top-level document and search actions, the following namespaces are available on the client:
`cat`, `cluster`, `eql`, `indices`, `ingest`, `nodes`, `snapshot`, `tasks`.

### EQL (Event Query Language)

Supported on Elasticsearch 8.19.x and 9.x.

```
# synchronous search (POST /{index}/_eql/search)
client.eql.search({:index => "events", :body => {"query" => "process where process.name == \"cmd.exe\""}})

# async search: ask for an id, then get / get_status / delete it
resp = JSON.parse(client.eql.search({:index => "events", :body => {"query" => "any where true", "wait_for_completion_timeout" => "0s", "keep_on_completion" => true}}))
id = resp["id"].as_s
client.eql.get({:id => id})          # GET    /_eql/search/{id}
client.eql.get_status({:id => id})   # GET    /_eql/search/status/{id}
client.eql.delete({:id => id})       # DELETE /_eql/search/{id}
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
