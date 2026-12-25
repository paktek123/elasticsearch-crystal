require "../../spec_helper"

describe "Graph explore" do
  client = Elasticsearch::Test.client
  index = "es-crystal-graph-index"

  it "finds vertices and connections" do
    client.indices.create({:index => index, :body => {"mappings" => {"properties" => {
      "user"    => {"type" => "keyword"},
      "product" => {"type" => "keyword"},
    }}}})
    ["alice", "bob", "carol"].each_with_index do |user, i|
      client.index({:index => index, :type => "_doc", :id => i.to_s, :refresh => true,
                    :body => {"user" => user, "product" => "midi"}})
    end

    begin
      response = client.graph.explore({:index => index, :body => {
        "query"       => {"term" => {"product" => "midi"}},
        "controls"    => {"use_significance" => false, "sample_size" => 100},
        "vertices"    => [{"field" => "product", "min_doc_count" => 1}],
        "connections" => {"vertices" => [{"field" => "user", "min_doc_count" => 1}]},
      }}).as(JSON::Any)
      response["vertices"].as_a.map(&.["term"].as_s).should contain "midi"
      response["connections"].as_a.should_not be_empty
    rescue ex : Elasticsearch::AuthorizationError
      raise ex unless ex.message.try(&.includes?("license"))
      pending!("graph needs a Platinum or trial license")
    end
  end
end
