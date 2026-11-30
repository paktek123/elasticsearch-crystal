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

### Multi search, search templates and stored scripts

```
# msearch: header/body pairs, sent as NDJSON (Content-Type: application/x-ndjson)
client.msearch({:index => "test_index", :body => [
  {} of String => String, {"query" => {"match" => {"title" => "foo"}}},
  {} of String => String, {"query" => {"match" => {"title" => "bar"}}},
]})

# stored mustache template: put, render, execute, delete
client.put_script({:id => "my_template", :body => {"script" => {
  "lang"   => "mustache",
  "source" => {"query" => {"match" => {"title" => "{{q}}"}}},
}}})
client.get_script({:id => "my_template"})
client.render_search_template({:id => "my_template", :body => {"params" => {"q" => "foo"}}})
client.search_template({:index => "test_index", :body => {"id" => "my_template", "params" => {"q" => "foo"}}})
client.delete_script({:id => "my_template"})

# inline template, and multi search with templates (NDJSON)
client.search_template({:index => "test_index", :body => {
  "source" => {"query" => {"match" => {"title" => "{{q}}"}}}, "params" => {"q" => "foo"},
}})
client.msearch_template({:index => "test_index", :body => [
  {} of String => String, {"id" => "my_template", "params" => {"q" => "foo"}},
]})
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
