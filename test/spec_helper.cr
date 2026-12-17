require "../src/elasticsearch/api"
require "spec"
require "json"
require "yaml"

module Elasticsearch
  module Test
    class Client < Elasticsearch::API::Client
    end
  end
end
