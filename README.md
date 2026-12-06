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

### Security API keys

```
# Create an API key (requires a security-enabled cluster and an authenticated client)
response = client.security.create_api_key({:body => {"name" => "my-app-key"}}).as(JSON::Any)

# Never print or log these values
id = response["id"].as_s
encoded = response["encoded"].as_s

client.security.get_api_key({:id => id})
client.security.authenticate
client.security.invalidate_api_key({:body => {"ids" => [id]}})

# Build a client that authenticates with the key. How the key is passed to the
# client depends on the authentication support in your version; the HTTP header
# it sends is `Authorization: ApiKey <encoded>`. Load it from the environment:
api_key = ENV["ES_API_KEY"] # placeholder, never hardcode a real key
```

Also available: `query_api_keys` and `update_api_key` (`:id`, optional `:body`). `create_api_key` and `update_api_key` accept `:refresh`.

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
