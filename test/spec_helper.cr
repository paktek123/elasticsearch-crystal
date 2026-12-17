require "../src/elasticsearch/api"
require "spec"
require "json"
require "yaml"

module Elasticsearch
  module Test
    class Client < Elasticsearch::API::Client
    end

    # True when the cluster is at least `major.minor`. Called while the spec files
    # load, to choose between `it` and `pending`. Returns true when the version
    # cannot be read, so that a missing cluster still fails loudly in the examples.
    def self.es_version_at_least?(client, major : Int32, minor : Int32) : Bool
      number = JSON.parse(client.info.to_s)["version"]["number"].as_s
      parts = number.split('.')
      {parts[0].to_i, parts[1].to_i} >= {major, minor}
    rescue
      true
    end
  end
end
