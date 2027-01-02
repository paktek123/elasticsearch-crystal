require "../../spec_helper_base"

module TypedAggregationsSpec
  record Book, title : String do
    include JSON::Serializable
  end

  # All values below are fake. Shapes follow ES 8.19 / 9.x responses.
  RESPONSE = %({"took":1,"timed_out":false,"_shards":{"total":1,"successful":1,"skipped":0,"failed":0},
    "hits":{"total":{"value":3,"relation":"eq"},"max_score":null,"hits":[]},
    "aggregations":{
      "avg_pages":{"value":15.5},
      "total":{"value":31},
      "no_docs":{"value":null},
      "newest":{"value":1735689600000,"value_as_string":"2025-01-01T00:00:00.000Z"},
      "authors":{"doc_count_error_upper_bound":0,"sum_other_doc_count":0,"buckets":[
        {"key":"fake","doc_count":2,"pages":{"value":10.0}},{"key":"other","doc_count":1,"pages":{"value":null}}]},
      "sizes":{"buckets":{"short":{"doc_count":2,"pages":{"value":10.0}},"long":{"doc_count":1}}},
      "by_day":{"buckets":{"2025-01-01":{"key_as_string":"2025-01-01","key":1735689600000,"doc_count":3}}},
      "pairs":{"after_key":{"author":"fake","year":2025},"buckets":[{"key":{"author":"fake","year":2025},"doc_count":2}]},
      "latest":{"hits":{"total":{"value":2,"relation":"eq"},"max_score":1.0,"hits":[
        {"_index":"books","_id":"1","_score":1.0,"_source":{"title":"Fake One"}}]}},
      "recent":{"doc_count":2,"inner":{"doc_count":1,"pages":{"value":10.0}}}
    }})

  def self.response(json = RESPONSE)
    Elasticsearch::Types::SearchResponse(Book).from_json(json)
  end
end

describe "Elasticsearch::Types aggregations" do
  response = TypedAggregationsSpec.response

  it "reads metric values, including null" do
    response.agg("avg_pages").value.should eq 15.5
    response.agg("total").value.should eq 31.0
    response.agg("no_docs").value.should be_nil
    response.agg("no_docs").doc_count.should be_nil
    response.agg("newest").value_as_string.should eq "2025-01-01T00:00:00.000Z"
    response.aggregations.not_nil!["avg_pages"]["value"].as_f.should eq 15.5
  end

  it "reads terms buckets and their sub-aggregations" do
    buckets = response.agg("authors").buckets
    buckets.map(&.key.as_s).should eq ["fake", "other"]
    buckets.map(&.doc_count).should eq [2_i64, 1_i64]
    buckets.map(&.agg("pages").value).should eq [10.0, nil]
    buckets.first.key_as_string.should be_nil
    buckets.first.agg?("doc_count").should be_nil
    buckets.first.raw["pages"]["value"].as_f.should eq 10.0
  end

  it "uses the object key of keyed buckets" do
    buckets = response.agg("sizes").buckets
    buckets.map(&.key.as_s).should eq ["short", "long"]
    buckets.first.agg("pages").value.should eq 10.0

    day = response.agg("by_day").buckets.first
    day.key.as_s.should eq "2025-01-01"
    day.key_as_string.should eq "2025-01-01"
    day.raw["key"].as_i64.should eq 1735689600000
  end

  it "reads a composite key" do
    key = response.agg("pairs").buckets.first.key
    key["author"].as_s.should eq "fake"
    key["year"].as_i.should eq 2025
    response.agg("pairs").raw["after_key"]["year"].as_i.should eq 2025
  end

  it "reads top_hits as typed hits" do
    hits = response.agg("latest").hits_as(TypedAggregationsSpec::Book)
    hits.total.not_nil!.value.should eq 2
    hits.hits.first.source.not_nil!.title.should eq "Fake One"
  end

  it "reads sub-aggregations of a single-bucket aggregation" do
    recent = response.agg("recent")
    recent.doc_count.should eq 2
    recent.agg("inner").agg("pages").value.should eq 10.0
    recent.agg?("absent").should be_nil
  end

  it "names a missing aggregation" do
    response.agg?("absent").should be_nil
    expect_raises(KeyError, %(Missing aggregation: "absent")) { response.agg("absent") }
    expect_raises(KeyError, %("absent")) { response.agg("authors").buckets.first.agg("absent") }
    expect_raises(KeyError, "no buckets") { response.agg("avg_pages").buckets }
  end

  it "has no aggregations when the response has none" do
    empty = TypedAggregationsSpec.response(%({"took":1,"timed_out":false,
      "_shards":{"total":1,"successful":1,"failed":0},"hits":{"hits":[]}}))
    empty.agg?("avg_pages").should be_nil
    expect_raises(KeyError, %("avg_pages")) { empty.agg("avg_pages") }
  end
end
