require "../support/fake_transport"
require "http/server"

describe "rank_eval, search_mvt and script APIs (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new
  body = {"metric" => {"precision" => {"k" => 3}}}

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "rank_eval POSTs the body with its query params" do
    client.rank_eval({:index => ["a", "b c"], :body => body, :allow_no_indices => false,
                      :expand_wildcards => ["open", "hidden"], :ignore_unavailable => true,
                      :search_type => "dfs_query_then_fetch"})
    request = client.recorder.last
    request.method.should eq "POST"
    request.path.should eq "a,b%20c/_rank_eval"
    request.body.should eq body.to_json
    request.params.should eq({"allow_no_indices" => "false", "expand_wildcards" => "open,hidden",
                              "ignore_unavailable" => "true", "search_type" => "dfs_query_then_fetch"})
  end

  it "rank_eval works without an index, and requires a body" do
    client.rank_eval({:body => body})
    client.recorder.last.path.should eq "_rank_eval"
    expect_raises(ArgumentError) { client.rank_eval({:index => "i"}) }
  end

  it "search_mvt POSTs to the tile path and asks for a vector tile" do
    arguments = {:index => "museums", :field => "a/b", :zoom => 13, :x => 4207, :y => 0, :body => {"size" => 1}, :exact_bounds => false,
                 :extent => 512, :grid_agg => "geohex", :grid_precision => 0, :grid_type => "point", :size => 5,
                 :track_total_hits => 100, :with_labels => true}
    client.search_mvt(arguments)
    request = client.recorder.last
    request.method.should eq "POST"
    request.path.should eq "museums/_mvt/a%2Fb/13/4207/0"
    request.body.should eq({"size" => 1}.to_json)
    request.params.should eq({"exact_bounds" => "false", "extent" => "512", "grid_agg" => "geohex",
                              "grid_precision" => "0", "grid_type" => "point", "size" => "5",
                              "track_total_hits" => "100", "with_labels" => "true"})
    request.headers.try(&.["Accept"]).should eq "application/vnd.mapbox-vector-tile"
    arguments.size.should eq 14
  end

  it "search_mvt requires every path part" do
    arguments = {:index => "i", :field => "f", :zoom => 1, :x => 1, :y => 1}
    arguments.each_key do |key|
      expect_raises(ArgumentError) { client.search_mvt(arguments.reject(key)) }
    end
    client.recorder.requests.should be_empty
  end

  it "scripts_painless_execute POSTs the body" do
    script = {"script" => {"source" => "1 + 1"}}
    client.scripts_painless_execute({:body => script})
    request = client.recorder.last
    request.method.should eq "POST"
    request.path.should eq "_scripts/painless/_execute"
    request.body.should eq script.to_json
    expect_raises(ArgumentError) { client.scripts_painless_execute }
  end

  it "get_script_context and get_script_languages GET their paths" do
    client.get_script_context
    client.get_script_languages
    client.recorder.requests.map { |r| {r.method, r.path} }.should eq [{"GET", "_script_context"}, {"GET", "_script_language"}]
  end
end

describe "search_mvt (wire)" do
  it "returns the response bytes unchanged, with matching media type headers" do
    tile = Bytes[0x1a, 0x00, 0xff, 0xfe, 0x80, 0x7b]
    sent = HTTP::Headers.new
    server = HTTP::Server.new do |context|
      sent = context.request.headers
      context.response.content_type = "application/vnd.mapbox-vector-tile"
      context.response.write(tile)
    end
    port = server.bind_unused_port.port
    spawn { server.listen }
    client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port, :compatibility_version => 8, :verify_product => 0})
    begin
      response = client.search_mvt({:index => "i", :field => "f", :zoom => 0, :x => 0, :y => 0, :body => {"size" => 1}})
      response.as(String).to_slice.should eq tile
      sent["Accept"].should eq "application/vnd.mapbox-vector-tile"
      sent["Content-Type"].should eq "application/json"
    ensure
      client.close
      server.close
    end
  end
end
