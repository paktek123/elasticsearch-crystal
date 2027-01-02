require "./support/fake_transport"

private def render(mapping, json : String)
  JSON.parse(mapping.to_json).should eq JSON.parse(json)
end

private def mapping
  Elasticsearch::DSL::Mapping.new
end

describe Elasticsearch::DSL::Mapping do
  it "renders an empty mapping" do
    render mapping, "{}"
  end

  it "renders fields with options, of any type" do
    built = mapping
      .field("title", "text", analyzer: "english", boost: nil)
      .field(:year, :integer, index: false)
      .field("later", "some_future_type", depth: 2)

    render built, %({"properties":{
      "title":{"type":"text","analyzer":"english"},
      "year":{"type":"integer","index":false},
      "later":{"type":"some_future_type","depth":2}}})
  end

  it "replaces a field added again" do
    render mapping.field("title", "text", analyzer: "english").field("title", "keyword"),
      %({"properties":{"title":{"type":"keyword"}}})
  end

  it "renders multi-fields" do
    render mapping.field("title", "text", fields: {raw: {type: "keyword"}}),
      %({"properties":{"title":{"type":"text","fields":{"raw":{"type":"keyword"}}}}})
  end

  it "renders an object inside a nested field" do
    author = mapping.field("name", "keyword")
    comment = mapping.field("stars", "integer").object("author", author, dynamic: false)

    render mapping.nested("comments", comment, include_in_parent: true),
      %({"properties":{"comments":{"type":"nested","include_in_parent":true,"properties":{
        "stars":{"type":"integer"},
        "author":{"type":"object","dynamic":false,"properties":{"name":{"type":"keyword"}}}}}}})
  end

  it "rejects top-level keys in the mapping of an object or nested field" do
    [mapping.runtime("day", "keyword"), mapping.meta(dynamic: "strict")].each do |inner|
      expect_raises(ArgumentError, "'a'") { mapping.object("a", inner) }
      expect_raises(ArgumentError, "'a'") { mapping.nested("a", inner) }
    end
  end

  it "renders runtime fields, replacing one added again" do
    built = mapping
      .runtime("day", "date")
      .runtime("day", "keyword", script: "emit('x')")
      .runtime(:total, :long)

    render built, %({"runtime":{"day":{"type":"keyword","script":"emit('x')"},"total":{"type":"long"}}})
  end

  it "renders the other top-level keys, replacing earlier values" do
    templates = [{strings: {match_mapping_type: "string", mapping: {type: "keyword"}}}]
    built = mapping
      .meta(dynamic: true, _source: {excludes: ["secret"]}, _routing: {required: true})
      .meta(dynamic: "strict", dynamic_templates: templates)

    render built, %({"dynamic":"strict","_source":{"excludes":["secret"]},"_routing":{"required":true},
      "dynamic_templates":[{"strings":{"match_mapping_type":"string","mapping":{"type":"keyword"}}}]})
  end

  it "does not let meta set properties or runtime" do
    expect_raises(ArgumentError, "'properties'") { mapping.meta(properties: {a: {type: "text"}}) }
    expect_raises(ArgumentError, "'runtime'") { mapping.meta(runtime: {a: {type: "long"}}) }
  end

  it "leaves the receiver unchanged" do
    base = mapping.field("title", "text").runtime("day", "keyword").meta(dynamic: false)
    json = base.to_json
    other = mapping.field("name", "keyword")

    base.field("title", "keyword")
    base.field("year", "integer")
    base.object("author", other)
    base.nested("comments", other)
    base.runtime("total", "long")
    base.meta(dynamic: true)

    base.to_json.should eq json
    render other, %({"properties":{"name":{"type":"keyword"}}})
  end

  it "returns the mapping object from to_h" do
    built = mapping.field("title", "text")
    built.to_h.should eq JSON.parse(%({"properties":{"title":{"type":"text"}}})).as_h
    built.to_h["properties"].as_h.clear
    built.to_h.should eq JSON.parse(built.to_json).as_h
  end

  it "is sent by indices.create and indices.put_mapping" do
    client = Elasticsearch::Test::FakeClient.new
    built = mapping.field("title", "text")
    json = %({"properties":{"title":{"type":"text"}}})

    client.indices.create({:index => "books", :body => {"mappings" => built}})
    client.recorder.last.method.should eq "PUT"
    client.recorder.last.path.should eq "books"
    client.recorder.last.body.should eq %({"mappings":#{json}})

    client.indices.put_mapping({:index => "books", :body => built})
    client.recorder.last.method.should eq "PUT"
    client.recorder.last.path.should eq "books/_mapping"
    client.recorder.last.body.should eq json
  end
end
