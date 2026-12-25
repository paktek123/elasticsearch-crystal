require "../../spec_helper"

describe "Search application" do
  client = Elasticsearch::Test.client
  name = "es-crystal-search-app"
  index = "es-crystal-search-app-index"

  after_each do
    # 403: the license does not include search applications
    client.search_application.delete({:name => name, :ignore => [403, 404]})
  end

  it "puts, renders, searches, lists and deletes an application" do
    client.index({:index => index, :type => "_doc", :id => "1", :refresh => true, :body => {"title" => "crystal"}})
    application = {
      "indices"  => [index],
      "template" => {"script" => {
        "source" => %({"query": {"match": {"title": "{{q}}"}}}),
        "params" => {"q" => "nothing"},
      }},
    }

    begin
      client.search_application.put({:name => name, :create => true, :body => application})
    rescue ex : Elasticsearch::AuthorizationError
      raise ex unless ex.message.try(&.includes?("license"))
      puts "Skipping search application spec, rejected for licensing: #{ex.message}"
      next
    end

    response = client.search_application.get({:name => name}).as(JSON::Any)
    response["indices"].as_a.map(&.as_s).should eq [index]

    body = {"params" => {"q" => "crystal"}}
    response = client.search_application.render_query({:name => name, :body => body}).as(JSON::Any)
    response["query"].to_json.should contain "crystal"

    response = client.search_application.search({:name => name, :typed_keys => true, :body => body}).as(JSON::Any)
    response["hits"]["hits"][0]["_id"].as_s.should eq "1"

    response = client.search_application.list({:q => name, :from => 0, :size => 10}).as(JSON::Any)
    response["results"].as_a.map(&.["name"].as_s).should contain name

    response = client.search_application.delete({:name => name}).as(JSON::Any)
    response["acknowledged"].as_bool.should be_true
  end
end
