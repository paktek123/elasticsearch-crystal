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
    # cannot be reached, so that a missing cluster still fails loudly in the examples.
    def self.es_version_at_least?(client, major : Int32, minor : Int32) : Bool
      number = client.info.as(JSON::Any)["version"]["number"].as_s
      parts = number.split('.')
      {parts[0].to_i, parts[1].to_i} >= {major, minor}
    rescue Socket::ConnectError | IO::Error
      true
    end
  end
end
