require "../../spec_helper_base"
require "../support/fake_transport"

module TypedReadResponsesSpec
  record Book, title : String do
    include JSON::Serializable
  end

  # Fixtures are hand-written with fake values, following the response shapes of
  # ES 8.19 / 9.6 in elasticsearch-specification.
  SHARDS = %("_shards":{"total":1,"successful":1,"skipped":0,"failed":0})
  HITS   = %("hits":{"total":{"value":1,"relation":"eq"},"max_score":1.0,"hits":[{"_index":"books","_id":"1","_score":1.0,"_source":{"title":"Fake"}}]})

  MSEARCH_8 = %({"took":4,"responses":[
    {"took":3,"timed_out":false,#{SHARDS},#{HITS},"status":200},
    {"error":{"root_cause":[{"type":"index_not_found_exception","reason":"no such index [nope]"}],"type":"index_not_found_exception","reason":"no such index [nope]","index":"nope"},"status":404}]})

  MSEARCH_9 = %({"took":2,"responses":[
    {"error":{"root_cause":[],"type":"search_phase_execution_exception","reason":"all shards failed","phase":"query","grouped":true,"failed_shards":[]},"status":400},
    {"took":1,"timed_out":false,#{SHARDS},#{HITS},"status":200,"some_9x_field":1}],"some_9x_field":{"a":1}})

  SCROLL_8 = %({"_scroll_id":"fakescroll8","took":2,"timed_out":false,"terminated_early":false,#{SHARDS},#{HITS}})

  SCROLL_9 = %({"_scroll_id":"fakescroll9","took":1,"timed_out":false,#{SHARDS},
    "hits":{"total":{"value":1,"relation":"eq"},"max_score":null,"hits":[]},"some_9x_field":true})

  FIELD_CAPS_8 = %({"indices":["books","old_books"],"fields":{
    "title":{"text":{"type":"text","metadata_field":false,"searchable":true,"aggregatable":false}},
    "_id":{"_id":{"type":"_id","metadata_field":true,"searchable":true,"aggregatable":false}}}})

  FIELD_CAPS_9 = %({"indices":["books","old_books"],"fields":{"pages":{
    "long":{"type":"long","metadata_field":false,"searchable":true,"aggregatable":false,
      "indices":["books"],"non_aggregatable_indices":["books"],"meta":{"unit":["page"]}},
    "keyword":{"type":"keyword","searchable":false,"aggregatable":true,"indices":["old_books"],
      "non_searchable_indices":["old_books"],"some_9x_field":1}}},"some_9x_field":1})

  ESQL_8 = %({"took":5,"is_partial":false,"columns":[{"name":"n","type":"long"},{"name":"title","type":"keyword"}],
    "values":[[1,"Fake"],[2,null]]})

  ESQL_9 = %({"took":3,"is_partial":true,"documents_found":2,"values_loaded":2,
    "columns":[{"name":"tags","type":"keyword","original_types":["keyword"]}],"values":[[["a","b"]]],
    "_clusters":{"total":1}})

  def self.client(body : String)
    c = Elasticsearch::Test::FakeClient.new
    # The real transport hands JSON bodies to the actions already parsed.
    c.recorder.response = Elasticsearch::API::Common::JsonResponse.new(200, JSON.parse(body), HTTP::Headers.new)
    c
  end
end

describe "Elasticsearch::Types msearch, scroll, field_caps and esql responses" do
  empty = {} of String => String
  searches = [empty, empty]

  it "msearch_as parses search responses and error items (8.19 and 9.6)" do
    client = TypedReadResponsesSpec.client(TypedReadResponsesSpec::MSEARCH_8)
    r = client.msearch_as(TypedReadResponsesSpec::Book, {:index => "books", :body => searches})
    client.recorder.last.path.should eq "books/_msearch"
    r.took.should eq 4
    ok = r.responses[0].as(Elasticsearch::Types::SearchResponse(TypedReadResponsesSpec::Book))
    ok.status.should eq 200
    ok.hits.hits.first.source.not_nil!.title.should eq "Fake"
    failed = r.responses[1].as(Elasticsearch::Types::MsearchError)
    failed.status.should eq 404
    failed.error.type.should eq "index_not_found_exception"

    r = TypedReadResponsesSpec.client(TypedReadResponsesSpec::MSEARCH_9).msearch_as(TypedReadResponsesSpec::Book, {:body => searches})
    r.responses[0].as(Elasticsearch::Types::MsearchError).error.reason.should eq "all shards failed"
    r.responses[1].should be_a(Elasticsearch::Types::SearchResponse(TypedReadResponsesSpec::Book))
  end

  it "msearch_as raises for a top-level error that was ignored" do
    client = TypedReadResponsesSpec.client(%({"error":{"type":"parse_exception","reason":"bad"},"status":400}))
    expect_raises(ArgumentError, "parse_exception") do
      client.msearch_as(TypedReadResponsesSpec::Book, {:body => searches})
    end
  end

  it "msearch_as names the bad field without quoting the response" do
    body = %({"took":1,"responses":[{"took":1,"timed_out":false,#{TypedReadResponsesSpec::SHARDS},
      "hits":{"hits":[{"_index":"books","_id":"1","_source":{"title":"other-hit-content"}},
        {"_index":"books","_id":"2","_source":{"title":5}}]},"status":200}]})
    client = TypedReadResponsesSpec.client(body)
    error = expect_raises(JSON::ParseException) do
      client.msearch_as(TypedReadResponsesSpec::Book, {:body => searches})
    end
    message = error.message.not_nil!
    message.should contain "TypedReadResponsesSpec::Book#title"
    message.should_not contain "other-hit-content"
  end

  it "msearch_as round-trips its items through to_json" do
    r = TypedReadResponsesSpec.client(TypedReadResponsesSpec::MSEARCH_8).msearch_as(TypedReadResponsesSpec::Book, {:body => searches})
    copy = Elasticsearch::Types::MsearchResponse(TypedReadResponsesSpec::Book).from_json(r.to_json)
    copy.responses.map(&.class).should eq r.responses.map(&.class)
  end

  it "scroll_as parses a page and its scroll id (8.19 and 9.6)" do
    client = TypedReadResponsesSpec.client(TypedReadResponsesSpec::SCROLL_8)
    r = client.scroll_as(TypedReadResponsesSpec::Book, {:scroll_id => "fake", :scroll => "1m"})
    client.recorder.last.path.should eq "_search/scroll"
    r.scroll_id.should eq "fakescroll8"
    r.hits.hits.first.source.not_nil!.title.should eq "Fake"

    r = TypedReadResponsesSpec.client(TypedReadResponsesSpec::SCROLL_9).scroll_as(TypedReadResponsesSpec::Book, {:scroll_id => "fake"})
    r.scroll_id.should eq "fakescroll9"
    r.hits.hits.should be_empty
  end

  it "field_caps_as parses capabilities by field and type (8.19 and 9.6)" do
    client = TypedReadResponsesSpec.client(TypedReadResponsesSpec::FIELD_CAPS_8)
    r = client.field_caps_as({:index => "books", :fields => "*"})
    client.recorder.last.path.should eq "books/_field_caps"
    r.indices.should eq ["books", "old_books"]
    r.fields["title"]["text"].searchable.should be_true
    r.fields["title"]["text"].indices.should be_nil
    r.fields["_id"]["_id"].metadata_field.should be_true

    r = TypedReadResponsesSpec.client(TypedReadResponsesSpec::FIELD_CAPS_9).field_caps_as({:fields => "pages"})
    r.fields["pages"]["long"].non_aggregatable_indices.should eq ["books"]
    r.fields["pages"]["long"].meta.not_nil!["unit"][0].as_s.should eq "page"
    r.fields["pages"]["keyword"].non_searchable_indices.should eq ["old_books"]
  end

  it "esql.query_as parses columns and values (8.19 and 9.6)" do
    client = TypedReadResponsesSpec.client(TypedReadResponsesSpec::ESQL_8)
    r = client.esql.query_as({:body => {"query" => "FROM books"}})
    client.recorder.last.path.should eq "_query"
    r.took.should eq 5
    r.is_partial.should be_false
    r.columns.map(&.name).should eq ["n", "title"]
    r.values[0][0].as_i.should eq 1
    r.values[1][1].raw.should be_nil

    r = TypedReadResponsesSpec.client(TypedReadResponsesSpec::ESQL_9).esql.query_as({:query => "FROM books"})
    r.is_partial.should be_true
    r.columns.first.type.should eq "keyword"
    r.values[0][0].as_a.size.should eq 2

    r = Elasticsearch::Types::EsqlResponse.from_json(%({"columns":[],"values":[]}))
    r.took.should be_nil
    r.is_partial.should be_nil
  end
end
