require "../../spec_helper"

record Book, title : String, pages : Int32 do
  include JSON::Serializable
end

# All values below are fake. Shapes follow ES 8.19 / 9.x responses.
SEARCH_8 = %({"took":3,"timed_out":false,"_shards":{"total":1,"successful":1,"skipped":0,"failed":0},
  "hits":{"total":{"value":2,"relation":"eq"},"max_score":1.5,"hits":[
  {"_index":"books","_id":"1","_score":1.5,"_source":{"title":"Fake One","pages":10},"sort":[1.5,"a"],"highlight":{"title":["<em>Fake</em> One"]}},
  {"_index":"books","_id":"2","_score":null,"_source":{"title":"Fake Two","pages":20}}]},
  "aggregations":{"p":{"value":15.0}},"pit_id":"fakepit","_scroll_id":"fakescroll","new_in_future":true})

SEARCH_9 = %({"took":1,"timed_out":false,"_shards":{"total":2,"successful":2,"skipped":0,"failed":0},
  "hits":{"total":{"value":0,"relation":"eq"},"max_score":null,"hits":[]},"some_9x_field":{"a":1}})

describe Elasticsearch::Types do
  it "parses a search response (8.19 shape) with typed source" do
    r = Elasticsearch::Types::SearchResponse(Book).from_json(SEARCH_8)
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
    r = Elasticsearch::Types::SearchResponse(Book).from_json(SEARCH_9)
    r.hits.hits.should be_empty
    r.hits.max_score.should be_nil
    r.aggregations.should be_nil
  end

  it "parses get, index and count responses" do
    g = Elasticsearch::Types::GetResponse(Book).from_json(
      %({"_index":"books","_id":"1","_version":2,"_seq_no":5,"_primary_term":1,"found":true,"_source":{"title":"Fake","pages":1}}))
    g.found.should be_true
    g.source.not_nil!.pages.should eq 1
    g.seq_no.should eq 5

    nf = Elasticsearch::Types::GetResponse(Book).from_json(%({"_index":"books","_id":"9","found":false}))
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
end
