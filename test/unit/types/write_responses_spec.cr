require "../../spec_helper_base"

module TypedWriteResponsesSpec
  record Book, title : String, pages : Int32 do
    include JSON::Serializable
  end

  # All values below are fake. Shapes follow ES 8.19 / 9.x responses.
  UPDATE_8 = %({"_index":"books","_id":"1","_version":3,"result":"updated","_shards":{"total":2,"successful":1,"failed":0},
    "_seq_no":4,"_primary_term":1,"forced_refresh":true,
    "get":{"_seq_no":4,"_primary_term":1,"found":true,"_source":{"title":"Fake","pages":2}}})

  UPDATE_9_NOOP = %({"_index":"books","_id":"1","_version":3,"result":"noop","_shards":{"total":0,"successful":0,"failed":0},
    "_seq_no":4,"_primary_term":1,"some_9x_field":1})

  DELETE_9 = %({"_index":"books","_id":"9","_version":1,"result":"not_found","_shards":{"total":2,"successful":1,"failed":0},
    "_seq_no":5,"_primary_term":1,"some_9x_field":{"a":1}})

  MGET = %({"docs":[
    {"_index":"books","_id":"1","_version":1,"_seq_no":0,"_primary_term":1,"found":true,"_source":{"title":"Fake","pages":1},"new_in_future":1},
    {"_index":"books","_id":"9","found":false},
    {"_index":"nope","_id":"1","error":{"root_cause":[],"type":"index_not_found_exception","reason":"no such index [nope]","index":"nope"}}],
    "some_9x_field":true})

  DELETE_BY_QUERY_8 = %({"took":147,"timed_out":false,"total":3,"deleted":2,"batches":1,"version_conflicts":1,"noops":0,
    "retries":{"bulk":0,"search":0},"throttled_millis":0,"requests_per_second":-1.0,"throttled_until_millis":0,
    "failures":[{"index":"books","id":"1","status":409,"cause":{"type":"version_conflict_engine_exception","reason":"fake"}}]})

  UPDATE_BY_QUERY_9 = %({"took":12,"timed_out":false,"total":3,"updated":2,"deleted":0,"batches":1,"version_conflicts":0,
    "noops":1,"failures":[],"some_9x_field":1})

  class StubClient < Elasticsearch::API::Client
    property canned : JSON::Any = JSON::Any.new({} of String => JSON::Any)

    def perform_request(method, path, params = {} of String => String, body = nil, headers : Hash(String, String)? = nil, opaque_id : String? = nil, *, ndjson : Bool = false, endpoint : String? = nil)
      Elasticsearch::API::Common::JsonResponse.new(200, canned, HTTP::Headers.new)
    end
  end

  def self.client(body : String)
    c = StubClient.new({:host => "localhost", :port => 9200})
    c.canned = JSON.parse(body)
    c
  end
end

describe "Elasticsearch::Types write and multi-document responses" do
  it "update_as parses the write result and the optional get section" do
    args = {:index => "books", :id => "1", :body => {"doc" => {"pages" => 2}}}
    u = TypedWriteResponsesSpec.client(TypedWriteResponsesSpec::UPDATE_8).update_as(TypedWriteResponsesSpec::Book, args)
    u.result.should eq "updated"
    u.version.should eq 3
    u.get.not_nil!.source.not_nil!.pages.should eq 2
    u.json_unmapped["forced_refresh"].as_bool.should be_true

    noop = TypedWriteResponsesSpec.client(TypedWriteResponsesSpec::UPDATE_9_NOOP).update_as(TypedWriteResponsesSpec::Book, args)
    noop.result.should eq "noop"
    noop.get.should be_nil
  end

  it "delete_as parses a delete response" do
    d = TypedWriteResponsesSpec.client(TypedWriteResponsesSpec::DELETE_9).delete_as({:index => "books", :type => "_doc", :id => "9"})
    d.should be_a(Elasticsearch::Types::DeleteResponse)
    d.result.should eq "not_found"
    d.seq_no.should eq 5
  end

  it "mget_as parses found, not found and failed items" do
    m = TypedWriteResponsesSpec.client(TypedWriteResponsesSpec::MGET).mget_as(TypedWriteResponsesSpec::Book, {:index => "books", :body => {"ids" => ["1", "9"]}})
    m.docs.size.should eq 3
    m.docs[0].source.not_nil!.title.should eq "Fake"
    m.docs[1].found.should be_false
    m.docs[1].source.should be_nil
    m.docs[1].error.should be_nil
    m.docs[2].found.should be_false
    m.docs[2].error.not_nil!.type.should eq "index_not_found_exception"
  end

  it "delete_by_query_as parses counts and failures" do
    r = TypedWriteResponsesSpec.client(TypedWriteResponsesSpec::DELETE_BY_QUERY_8).delete_by_query_as({:index => "books", :q => "title:fake"})
    r.total.should eq 3
    r.deleted.should eq 2
    r.updated.should be_nil
    r.version_conflicts.should eq 1
    r.failures.not_nil!.first["status"].as_i.should eq 409
  end

  it "update_by_query_as parses counts, and a task-only response" do
    r = TypedWriteResponsesSpec.client(TypedWriteResponsesSpec::UPDATE_BY_QUERY_9).update_by_query_as({:index => "books"})
    r.updated.should eq 2
    r.noops.should eq 1
    r.task.should be_nil

    t = TypedWriteResponsesSpec.client(%({"task":"fakenode:123"})).update_by_query_as({:index => "books", :wait_for_completion => "false"})
    t.task.should eq "fakenode:123"
    t.total.should be_nil
  end
end
