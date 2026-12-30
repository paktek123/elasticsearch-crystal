require "../../spec_helper"

private alias Q = Elasticsearch::DSL::Q

describe Elasticsearch::DSL::Q do
  it "runs span_near, intervals, geo_shape and geo_grid queries" do
    client = Elasticsearch::Test.client
    index = "dsl_span_shape_test"
    client.indices.delete({:index => index, :ignore => 404})
    begin
      client.indices.create({:index => index, :body => {"mappings" => {"properties" => {
        "title"    => {"type" => "text"},
        "location" => {"type" => "geo_shape"},
      }}}})
      # Berlin and New York, as [lon, lat].
      [{"crystal is a fast language", [13.4, 52.5]},
       {"a language that is fast like crystal", [-74.0, 40.7]}].each_with_index do |(title, coordinates), i|
        body = {"title" => title, "location" => {"type" => "point", "coordinates" => coordinates}}
        client.index({:index => index, :id => i.to_s, :body => body})
      end
      client.indices.refresh({:index => index})

      envelope = {type: "envelope", coordinates: [[13.0, 53.0], [14.0, 52.0]]}
      {
        {Q.span_near([Q.span_term("title", "crystal"), Q.span_term("title", "fast")], slop: 2, in_order: true), "0"},
        {Q.intervals("title", {match: {query: "fast like", max_gaps: 0, ordered: true}}), "1"},
        {Q.geo_shape("location", shape: envelope, relation: "within"), "0"},
        {Q.geo_grid("location", geohash: "u3", boost: 2), "0"},
      }.each do |(query, id)|
        response = client.search({:index => index, :body => Elasticsearch::DSL::Search.new.query(query)}).as(JSON::Any)
        response["hits"]["hits"].as_a.map(&.["_id"].as_s).should eq [id]
      end
    ensure
      client.indices.delete({:index => index, :ignore => 404})
    end
  end
end
