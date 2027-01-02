require "../../spec_helper_base"
require "big/json"

module TypedResponsesSpec
  record Book, title : String, pages : Int32 do
    include JSON::Serializable
  end

  record Mixed, value : Int32 | Bool do
    include JSON::Serializable
  end

  record Dated, at : Time do
    include JSON::Serializable
  end

  record Priced, price : BigDecimal do
    include JSON::Serializable
  end

  # Accepts "ok" only. Raises the exception named by the first word otherwise, with
  # the whole value as its message.
  module RaisingConverter
    def self.from_json(pull : JSON::PullParser) : String
      value = pull.read_string
      return value if value == "ok"
      raise KeyError.new(value) if value.starts_with?("key")
      raise Exception.new(value, cause: Exception.new(value)) if value.starts_with?("nested")
      raise JSON::ParseException.new(value, 1, 1)
    end
  end

  struct Converted
    include JSON::Serializable

    @[JSON::Field(converter: TypedResponsesSpec::RaisingConverter)]
    getter code : String
  end

  # All values below are fake. Shapes follow ES 8.19 / 9.x responses.
  SEARCH_8 = %({"took":3,"timed_out":false,"_shards":{"total":1,"successful":1,"skipped":0,"failed":0},
    "hits":{"total":{"value":2,"relation":"eq"},"max_score":1.5,"hits":[
    {"_index":"books","_id":"1","_score":1.5,"_source":{"title":"Fake One","pages":10},"sort":[1.5,"a"],"highlight":{"title":["<em>Fake</em> One"]}},
    {"_index":"books","_id":"2","_score":null,"_source":{"title":"Fake Two","pages":20}}]},
    "aggregations":{"p":{"value":15.0}},"pit_id":"fakepit","_scroll_id":"fakescroll","new_in_future":true})

  SEARCH_9 = %({"took":1,"timed_out":false,"_shards":{"total":2,"successful":2,"skipped":0,"failed":0},
    "hits":{"total":{"value":0,"relation":"eq"},"max_score":null,"hits":[]},"some_9x_field":{"a":1}})

  HIT_FIELDS = %({"_index":"books","_id":"1","_score":1.0,"_source":{"title":"Fake","pages":1},
    "fields":{"title":["Fake"]},"matched_queries":["by_title","by_pages"],
    "_explanation":{"value":1.0,"description":"fake","details":[]},
    "_ignored":["tags"],"ignored_field_values":{"tags":["too long"]},
    "_shard":"[books][0]","_node":"fakenode","_routing":"r1","_seq_no":7,"_primary_term":2,"_version":3,"_rank":1,
    "inner_hits":{"chapters":{"hits":{"total":{"value":1,"relation":"eq"},"max_score":1.0,"hits":[
      {"_index":"books","_id":"1","_nested":{"field":"chapters","offset":1,"_nested":{"field":"pages","offset":0}},
       "_score":1.0,"_source":{"number":2},"matched_queries":{"by_number":0.5},
       "inner_hits":{"notes":{"hits":{"hits":[{"_index":"books","_source":{"text":"n"}}]}}}}]}}},
    "slice_in_future":"s"})

  SEARCH_EXTRAS = %({"took":1,"timed_out":true,"_shards":{"total":1,"successful":1,"failed":0},"hits":{"hits":[]},
    "suggest":{"s":[{"text":"fke","offset":0,"length":3,"options":[]}]},"profile":{"shards":[]},
    "_clusters":{"total":2,"successful":2,"skipped":0},"num_reduce_phases":3,"terminated_early":true})

  class StubClient < Elasticsearch::API::Client
    property canned : JSON::Any | String = JSON::Any.new({} of String => JSON::Any)

    def perform_request(method, path, params = {} of String => String, body = nil, headers : Hash(String, String)? = nil, opaque_id : String? = nil, *, ndjson : Bool = false, endpoint : String? = nil)
      if (c = canned).is_a?(String)
        Elasticsearch::API::Common::Response.new(200, c, HTTP::Headers.new)
      else
        Elasticsearch::API::Common::JsonResponse.new(200, c, HTTP::Headers.new)
      end
    end
  end

  def self.client(body : String)
    c = StubClient.new({:host => "localhost", :port => 9200})
    c.canned = JSON.parse(body)
    c
  end
end

describe Elasticsearch::Types do
  it "parses a search response (8.19 shape) with typed source" do
    r = Elasticsearch::Types::SearchResponse(TypedResponsesSpec::Book).from_json(TypedResponsesSpec::SEARCH_8)
    r.took.should eq 3
    r.shards.successful.should eq 1
    r.hits.total.not_nil!.relation.should eq "eq"
    r.hits.max_score.should eq 1.5
    h = r.hits.hits.first
    h.id.should eq "1"
    h.source.not_nil!.title.should eq "Fake One"
    h.highlight.not_nil!["title"].first.should contain "Fake"
    h.sort.not_nil!.size.should eq 2
    r.hits.hits[1].score.should be_nil
    r.aggregations.not_nil!["p"]["value"].as_f.should eq 15.0
    r.pit_id.should eq "fakepit"
    r.scroll_id.should eq "fakescroll"
  end

  it "parses a search response (9.x shape) and tolerates unknown fields" do
    r = Elasticsearch::Types::SearchResponse(TypedResponsesSpec::Book).from_json(TypedResponsesSpec::SEARCH_9)
    r.hits.hits.should be_empty
    r.hits.max_score.should be_nil
    r.aggregations.should be_nil
  end

  it "parses get, index and count responses" do
    g = Elasticsearch::Types::GetResponse(TypedResponsesSpec::Book).from_json(
      %({"_index":"books","_id":"1","_version":2,"_seq_no":5,"_primary_term":1,"found":true,"_source":{"title":"Fake","pages":1}}))
    g.found.should be_true
    g.source.not_nil!.pages.should eq 1
    g.seq_no.should eq 5

    nf = Elasticsearch::Types::GetResponse(TypedResponsesSpec::Book).from_json(%({"_index":"books","_id":"9","found":false}))
    nf.source.should be_nil

    i = Elasticsearch::Types::IndexResponse.from_json(
      %({"_index":"books","_id":"1","_version":1,"result":"created","_shards":{"total":2,"successful":1,"failed":0},"_seq_no":0,"_primary_term":1}))
    i.result.should eq "created"
    i.primary_term.should eq 1

    c = Elasticsearch::Types::CountResponse.from_json(%({"count":42,"_shards":{"total":1,"successful":1,"skipped":0,"failed":0}}))
    c.count.should eq 42
  end

  it "parses a bulk response with per-item errors" do
    b = Elasticsearch::Types::BulkResponse.from_json(%({"took":7,"errors":true,"items":[
      {"index":{"_index":"books","_id":"1","_version":1,"result":"created","status":201}},
      {"create":{"_index":"books","_id":"1","status":409,"error":{"type":"version_conflict_engine_exception","reason":"fake conflict"}}}]}))
    b.errors.should be_true
    b.items[0]["index"].status.should eq 201
    b.items[1]["create"].error.not_nil!.type.should eq "version_conflict_engine_exception"
  end

  it "search_as, get_as, index_as, count_as and bulk_as parse real JSON::Any bodies" do
    s = TypedResponsesSpec.client(TypedResponsesSpec::SEARCH_8).search_as(TypedResponsesSpec::Book, {:index => "books"})
    s.hits.hits.first.source.not_nil!.title.should eq "Fake One"

    g = TypedResponsesSpec.client(%({"_index":"books","_id":"1","found":true,"_source":{"title":"Fake","pages":1}})).get_as(TypedResponsesSpec::Book, {:index => "books", :id => "1"})
    g.source.not_nil!.pages.should eq 1

    i = TypedResponsesSpec.client(%({"_index":"books","_id":"1","_version":1,"result":"created"})).index_as({:index => "books", :type => "_doc", :id => "1", :body => {"a" => "b"}})
    i.result.should eq "created"

    c = TypedResponsesSpec.client(%({"count":42,"_shards":{"total":1,"successful":1,"skipped":0,"failed":0}})).count_as({:index => "books"})
    c.count.should eq 42

    b = TypedResponsesSpec.client(%({"took":1,"errors":false,"items":[]})).bulk_as({:body => [] of String})
    b.errors.should be_false
  end

  it "raises a clear error for error bodies and non-JSON bodies" do
    err = TypedResponsesSpec.client(%({"error":{"type":"index_not_found_exception","reason":"no such index [x]"},"status":404}))
    ex = expect_raises(ArgumentError) { err.count_as({:index => "x"}) }
    ex.message.not_nil!.should contain "index_not_found_exception"
    ex.message.not_nil!.should contain "no such index"

    raw = TypedResponsesSpec.client("{}")
    raw.canned = "not json"
    error = expect_raises(ArgumentError, /expected JSON response, got 8 bytes of text/) { raw.count_as({:index => "x"}) }
    error.message.to_s.should_not contain("not json")
  end

  it "names the types and attributes when a response does not fit" do
    hit = ->(source : String) do
      TypedResponsesSpec.client(%({"took":1,"timed_out":false,"_shards":{"total":1,"successful":1,"failed":0},"hits":{"hits":[{"_index":"b","_id":"1","_source":#{source}}]}}))
    end

    error = expect_raises(JSON::SerializableError, /Expected Int but was String/) { hit.call(%({"title":"t","pages":"sample"})).search_as(TypedResponsesSpec::Book) }
    error.message.to_s.should contain("Book#pages")
    error.message.to_s.should contain("#hits")
    error.klass.should contain("SearchResponse")

    error = expect_raises(JSON::SerializableError, /Missing JSON attribute: title/i) { hit.call(%({"pages":1})).search_as(TypedResponsesSpec::Book) }
    error.message.to_s.should contain("Book")

    error = expect_raises(JSON::SerializableError, /Couldn't parse \(.*\)/) { hit.call(%({"value":"sample"})).search_as(TypedResponsesSpec::Mixed) }
    error.message.to_s.should contain("Mixed#value")
    error.inspect_with_backtrace.should_not contain("sample")

    error = expect_raises(JSON::ParseException, /declared type/) { hit.call(%({"at":"sample"})).search_as(TypedResponsesSpec::Dated) }
    error.inspect_with_backtrace.should_not contain("sample")
  end

  it "raises JSON::ParseException naming the type when a BigDecimal or a converter does not accept a value" do
    get = ->(source : String) { TypedResponsesSpec.client(%({"_index":"b","_id":"1","found":true,"_source":#{source}})) }

    get.call(%({"price":"1.50"})).get_as(TypedResponsesSpec::Priced, {:index => "b", :id => "1"}).source.not_nil!.price.should eq BigDecimal.new("1.5")

    error = expect_raises(JSON::ParseException, /declared type/) do
      get.call(%({"price":"sample"})).get_as(TypedResponsesSpec::Priced, {:index => "b", :id => "1"})
    end
    error.message.to_s.should contain("Priced")
    error.inspect_with_backtrace.should_not contain("sample")
    error.cause.should be_nil

    get.call(%({"code":"ok"})).get_as(TypedResponsesSpec::Converted, {:index => "b", :id => "1"}).source.not_nil!.code.should eq "ok"

    ["key sample", "nested sample", "sample", "Expected date but was sample", "Couldn't parse sample from the field"].each do |value|
      error = expect_raises(JSON::ParseException, /declared type/) do
        get.call({"code" => value}.to_json).get_as(TypedResponsesSpec::Converted, {:index => "b", :id => "1"})
      end
      error.message.to_s.should contain("Converted")
      error.inspect_with_backtrace.should_not contain("sample")
      error.cause.should be_nil
    end
  end

  it "parses every hit field" do
    h = Elasticsearch::Types::Hit(TypedResponsesSpec::Book).from_json(TypedResponsesSpec::HIT_FIELDS)
    h.fields.not_nil!["title"][0].as_s.should eq "Fake"
    h.matched_queries.should eq ["by_title", "by_pages"]
    h.explanation.not_nil!["description"].as_s.should eq "fake"
    h.ignored.should eq ["tags"]
    h.ignored_field_values.not_nil!["tags"].first.as_s.should eq "too long"
    h.shard.should eq "[books][0]"
    h.node.should eq "fakenode"
    h.routing.should eq "r1"
    h.seq_no.should eq 7
    h.primary_term.should eq 2
    h.version.should eq 3
    h.rank.should eq 1
    h.nested.should be_nil
    h.json_unmapped.keys.should eq ["slice_in_future"]
  end

  it "parses nested inner_hits and scored matched_queries" do
    h = Elasticsearch::Types::Hit(TypedResponsesSpec::Book).from_json(TypedResponsesSpec::HIT_FIELDS)
    chapters = h.inner_hits.not_nil!["chapters"].hits
    chapters.total.not_nil!.value.should eq 1
    inner = chapters.hits.first
    inner.source.not_nil!["number"].as_i.should eq 2
    inner.matched_queries.should eq({"by_number" => 0.5})
    nested = inner.nested.not_nil!
    {nested.field, nested.offset}.should eq({"chapters", 1})
    nested.nested.not_nil!.field.should eq "pages"
    nested.nested.not_nil!.nested.should be_nil
    inner.inner_hits.not_nil!["notes"].hits.hits.first.source.not_nil!["text"].as_s.should eq "n"
  end

  it "leaves the optional hit and search response fields nil when absent" do
    r = Elasticsearch::Types::SearchResponse(TypedResponsesSpec::Book).from_json(TypedResponsesSpec::SEARCH_8)
    h = r.hits.hits[1]
    {h.fields, h.inner_hits, h.matched_queries, h.explanation, h.nested, h.ignored, h.ignored_field_values}.to_a.compact.should be_empty
    {h.shard, h.node, h.routing, h.seq_no, h.primary_term, h.version, h.rank}.to_a.compact.should be_empty
    {r.suggest, r.profile, r.clusters, r.num_reduce_phases, r.terminated_early}.to_a.compact.should be_empty
  end

  it "parses the extra search response fields through search_as" do
    r = TypedResponsesSpec.client(TypedResponsesSpec::SEARCH_EXTRAS).search_as(TypedResponsesSpec::Book, {:index => "books"})
    r.suggest.not_nil!["s"][0]["text"].as_s.should eq "fke"
    r.profile.not_nil!["shards"].as_a.should be_empty
    r.clusters.not_nil!["total"].as_i.should eq 2
    r.num_reduce_phases.should eq 3
    r.terminated_early.should be_true
    r.json_unmapped.should be_empty
  end

  it "parses a hit without _id" do
    r = Elasticsearch::Types::SearchResponse(TypedResponsesSpec::Book).from_json(
      %({"took":1,"timed_out":false,"_shards":{"total":1,"successful":1,"failed":0},"hits":{"hits":[{"_index":"books","_source":{"title":"F","pages":1}}]}}))
    r.hits.hits.first.id.should be_nil
  end
end
