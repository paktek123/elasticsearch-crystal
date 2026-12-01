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
