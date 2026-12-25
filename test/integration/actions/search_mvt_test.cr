require "../../spec_helper"

describe "Action: search_mvt" do
  client = Elasticsearch::Test.client
  index = "test_search_mvt"

  after_each do
    client.indices.delete({:index => index, :ignore => 404})
  end

  it "returns a binary vector tile" do
    client.indices.create({:index => index, :body => {
      "mappings" => {"properties" => {"location" => {"type" => "geo_point"}}},
    }})
    client.index({:index => index, :type => "_doc", :id => "1", :refresh => true,
                  :body => {"location" => {"lat" => 52.37, "lon" => 4.89}}})

    tile = client.search_mvt({:index => index, :field => "location", :zoom => 0, :x => 0, :y => 0}).as(String)
    tile.bytesize.should be > 0
  end
end
