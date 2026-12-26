require "../spec_helper_base"
require "yaml"
require "../../src/version"

# Stand-ins for an application's own constants: the specs would not compile if the
# shard still defined these at the top level.
VERSION                = "my-app"
SERVERLESS_API_VERSION = "my-app"

describe "Elasticsearch::API::VERSION" do
  it "equals the version in shard.yml" do
    shard = YAML.parse({{ read_file("#{__DIR__}/../../shard.yml") }})
    Elasticsearch::API::VERSION.should eq shard["version"].as_s
  end
end
