require "../../spec_helper"

private def mappings(client, index)
  client.indices.get_mapping({:index => index}).as(JSON::Any)[index]["mappings"]
end

describe Elasticsearch::DSL::Mapping do
  it "creates an index with a built mapping and adds a field to it" do
    client = Elasticsearch::Test.client
    index = "dsl_mapping_test"
    client.indices.delete({:index => index, :ignore => 404})
    begin
      comment = Elasticsearch::DSL::Mapping.new
        .field("stars", "integer")
        .object("author", Elasticsearch::DSL::Mapping.new.field("name", "keyword"))
      mapping = Elasticsearch::DSL::Mapping.new
        .field("title", "text", analyzer: "english", fields: {raw: {type: "keyword"}})
        .nested("comments", comment)
        .runtime("title_length", "long", script: "emit(doc['title.raw'].value.length())")
        .meta(dynamic: "strict", _meta: {version: 1})

      client.indices.create({:index => index, :body => {"mappings" => mapping}})

      created = mappings(client, index)
      created["dynamic"].as_s.should eq "strict"
      created["_meta"]["version"].as_i.should eq 1
      title = created["properties"]["title"]
      title["analyzer"].as_s.should eq "english"
      title["fields"]["raw"]["type"].as_s.should eq "keyword"
      comments = created["properties"]["comments"]
      comments["type"].as_s.should eq "nested"
      comments["properties"]["stars"]["type"].as_s.should eq "integer"
      comments["properties"]["author"]["properties"]["name"]["type"].as_s.should eq "keyword"
      created["runtime"]["title_length"]["type"].as_s.should eq "long"

      added = Elasticsearch::DSL::Mapping.new.field("year", "integer")
      client.indices.put_mapping({:index => index, :body => added})

      updated = mappings(client, index)["properties"]
      updated["year"]["type"].as_s.should eq "integer"
      updated["title"]["type"].as_s.should eq "text"
    ensure
      client.indices.delete({:index => index, :ignore => 404})
    end
  end
end
