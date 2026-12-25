require "../../spec_helper"

describe "Action: knn_eval" do
  client = Elasticsearch::Test.client
  index = "test_knn_eval"

  after_each do
    client.indices.delete({:index => index, :ignore => 404})
  end

  it "reports the recall of kNN settings (ES >= 9.6)" do
    skip_unless_es(">= 9.6")

    begin
      client.indices.create({:index => index, :body => {
        "settings" => {"number_of_shards" => 1, "number_of_replicas" => 0},
        "mappings" => {"properties" => {"vec" => {
          "type" => "dense_vector", "dims" => 64, "index" => true, "similarity" => "cosine",
          "index_options" => {"type" => "bbq_disk"},
        }}},
      }})
      20.times do |i|
        vector = Array.new(64) { |d| Math.sin((i + 1) * (d + 1)) }
        client.index({:index => index, :type => "_doc", :id => i.to_s, :refresh => true, :body => {"vec" => vector}})
      end
    rescue ex : Elasticsearch::AuthorizationError
      raise ex unless ex.message.try(&.includes?("license"))
      pending!("the bbq_disk index type needs an Enterprise or trial license")
    end

    response = client.knn_eval({:index => index, :body => {
      "field"        => "vec",
      "k"            => 3,
      "query_source" => {"from" => "docs", "size" => 5},
      "knn_settings" => [{"visit_percentage" => 100}],
    }}).as(JSON::Any)
    response["results"].as_a.size.should eq 1
  end
end
