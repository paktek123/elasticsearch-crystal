require "../spec_helper_base"
require "yaml"
require "../../src/version"

describe "Elasticsearch::API::VERSION" do
  it "equals the version in shard.yml" do
    shard = YAML.parse({{ read_file("#{__DIR__}/../../shard.yml") }})
    Elasticsearch::API::VERSION.should eq shard["version"].as_s
  end

  it "does not define top-level constants that could clash with an application's" do
    {{ @top_level.has_constant?("VERSION") }}.should be_false
    {{ @top_level.has_constant?("SERVERLESS_API_VERSION") }}.should be_false
  end
end
