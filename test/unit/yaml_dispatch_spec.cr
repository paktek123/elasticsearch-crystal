require "./support/fake_transport"
require "../yaml/dispatch"

private def call(api : String, yaml : String)
  client = Elasticsearch::Test::FakeClient.new
  args = JSON.parse(yaml).as_h
  Elasticsearch::YamlRunner::Dispatch::TABLE[api].call(client, args)
  client.recorder.last
end

describe Elasticsearch::YamlRunner::Dispatch do
  it "calls the document APIs without a type" do
    request = call("get", %({"index": "i", "id": "1"}))
    {request.method, request.path}.should eq({"GET", "i/_doc/1"})
    request.params.should be_empty
  end

  it "lets the server generate the id when index has none" do
    request = call("index", %({"index": "i", "body": {"a": "b"}, "refresh": true}))
    {request.method, request.path}.should eq({"POST", "i/_doc"})
    request.params.should eq({"refresh" => "true"})
    request.body.should eq %({"a":"b"})
  end

  it "sends a bulk body list as NDJSON" do
    request = call("bulk", %({"body": [{"index": {"_index": "i"}}, {"a": "b"}]}))
    request.body.should eq %({"index":{"_index":"i"}}\n{"a":"b"}\n)
  end

  it "creates with a numeric id" do
    request = call("create", %({"index": "i", "id": 42, "body": {"a": "b"}}))
    request.path.should end_with("/42")
    request.body.should eq %({"a":"b"})
  end

  it "calls the other document APIs" do
    {
      {"update", %({"index": "i", "id": "1", "body": {"doc": {}}}), "POST", "i/_update/1"},
      {"mget", %({"body": {"docs": []}}), "GET", "_mget"},
      {"get_source", %({"index": "i", "id": "1"}), "GET", "i/_source/1"},
      {"exists_source", %({"index": "i", "id": "1"}), "HEAD", "i/_source/1"},
      {"explain", %({"index": "i", "id": "1", "body": {}}), "GET", "i/_explain/1"},
      {"termvectors", %({"index": "i", "id": "1"}), "GET", "i/_termvectors/1"},
      {"delete_by_query", %({"index": "i", "body": {}}), "POST", "i/_delete_by_query"},
      {"update_by_query", %({"index": "i", "body": {}}), "POST", "i/_update_by_query"},
      {"indices.refresh", %({}), "POST", "_refresh"},
      {"indices.get_field_mapping", %({"index": "i", "fields": "f"}), "GET", "i/_mapping/field/f"},
      {"indices.refresh", %({"index": "i"}), "POST", "i/_refresh"},
    }.each do |api, args, method, path|
      request = call(api, args)
      {request.method, request.path}.should eq({method, path})
    end
  end

  it "passes term_statistics on mtermvectors" do
    request = call("mtermvectors", %({"term_statistics": true, "body": {"docs": []}}))
    {request.method, request.path}.should eq({"GET", "_mtermvectors"})
    request.params.should eq({"term_statistics" => "true"})
  end

  it "passes wait_for_completion and scroll on reindex" do
    request = call("reindex", %({"wait_for_completion": false, "scroll": "10s", "body": {}}))
    {request.method, request.path}.should eq({"POST", "_reindex"})
    request.params.should eq({"wait_for_completion" => "false", "scroll" => "10s"})
  end

  it "sends the rethrottle calls to their task" do
    args = %({"task_id": "node:7", "requests_per_second": 2})
    {"reindex_rethrottle" => "_reindex", "delete_by_query_rethrottle" => "_delete_by_query"}.each do |api, prefix|
      request = call(api, args)
      {request.method, request.path}.should eq({"POST", "#{prefix}/node%3A7/_rethrottle"})
      request.params.should eq({"requests_per_second" => "2"})
    end
  end

  it "passes ignore on to the client" do
    request = call("indices.delete", %({"index": "i", "ignore": 404}))
    request.params.should eq({"ignore" => "404"})
  end

  it "calls the cat, cluster and nodes APIs" do
    {
      {"cat.health", %({"format": "json"}), "GET", "_cat/health"},
      {"cat.aliases", %({"format": "json", "expand_wildcards": "all"}), "GET", "_cat/aliases"},
      {"cat.nodes", %({"full_id": true, "h": "id"}), "GET", "_cat/nodes"},
      {"cluster.health", %({}), "GET", "_cluster/health"},
      {"cluster.info", %({"target": "_all"}), "GET", "_info/_all"},
      {"cluster.put_component_template", %({"name": "t", "body": {}}), "PUT", "_component_template/t"},
      {"cluster.post_voting_config_exclusions", %({"node_ids": "n"}), "POST", "_cluster/voting_config_exclusions"},
      {"indices.put_alias", %({"index": "i", "name": "a"}), "PUT", "i/_alias/a"},
      {"nodes.hot_threads", %({"type": "cpu"}), "GET", "_nodes/hot_threads"},
      {"nodes.clear_repositories_metering_archive", %({"node_id": "n", "max_archive_version": 1}), "DELETE", "_nodes/n/_repositories_metering/1"},
      {"transform.put_transform", %({"transform_id": "t", "body": {}}), "PUT", "_transform/t"},
    }.each do |api, args, method, path|
      request = call(api, args)
      {request.method, request.path}.should eq({method, path})
    end
  end

  it "calls the management APIs" do
    {
      {"enrich.execute_policy", %({"name": "p"}), "PUT", "_enrich/policy/p/_execute"},
      {"ilm.get_lifecycle", %({"policy": "p"}), "GET", "_ilm/policy/p"},
      {"indices.create_data_stream", %({"name": "d"}), "PUT", "_data_stream/d"},
      {"indices.reload_search_analyzers", %({"index": "i"}), "POST", "i/_reload_search_analyzers"},
      {"ingest.put_pipeline", %({"id": "p", "body": {}}), "PUT", "_ingest/pipeline/p"},
      {"logstash.get_pipeline", %({"id": "p"}), "GET", "_logstash/pipeline/p"},
      {"query_rules.get_rule", %({"ruleset_id": "s", "rule_id": "r"}), "GET", "_query_rules/s/_rule/r"},
      {"synonyms.get_synonym_rule", %({"set_id": "s", "rule_id": "r"}), "GET", "_synonyms/s/r"},
      {"tasks.cancel", %({"actions": "a"}), "POST", "_tasks/_cancel"},
    }.each do |api, args, method, path|
      request = call(api, args)
      {request.method, request.path}.should eq({method, path})
    end
  end

  it "calls the search and query-language APIs" do
    {
      {"async_search.submit", %({"index": "i", "q": "a", "keep_on_completion": true}), "POST", "i/_async_search"},
      {"eql.search", %({"index": "i", "wait_for_completion_timeout": "0s", "body": {}}), "GET", "i/_eql/search"},
      {"esql.put_view", %({"name": "v", "body": {}}), "PUT", "_query/view/v"},
      {"open_point_in_time", %({"index": "i", "keep_alive": "1m"}), "POST", "i/_pit"},
      {"sql.query", %({"format": "json", "body": {}}), "POST", "_sql"},
    }.each do |api, args, method, path|
      request = call(api, args)
      {request.method, request.path}.should eq({method, path})
    end
  end

  it "does not encode a JSON string body twice" do
    request = call("ilm.put_lifecycle", {"policy" => "p", "body" => %({"policy": {}})}.to_json)
    request.body.should eq %({"policy":{}})
  end

  it "sends an msearch body list as NDJSON" do
    {"msearch" => "_msearch", "msearch_template" => "_msearch/template"}.each do |api, path|
      request = call(api, %({"body": [{}, {"a": "b"}]}))
      request.path.should eq path
      request.body.should eq %({}\n{"a":"b"}\n)
      expect_raises(ArgumentError) { call(api, %({"body": true})) }
    end
  end

  it "calls the indices APIs" do
    {
      {"indices.add_block", %({"index": "i", "block": "write"}), "PUT", "i/_block/write"},
      {"indices.clone", %({"index": "i", "target": "t", "body": {}}), "PUT", "i/_clone/t"},
      {"indices.exists_template", %({"name": "t"}), "HEAD", "_template/t"},
      {"indices.resolve_index", %({"name": "n"}), "GET", "_resolve/index/n"},
      {"indices.rollover", %({"alias": "a"}), "POST", "a/_rollover"},
      {"cluster.health", %({"wait_for_status": "yellow"}), "GET", "_cluster/health"},
    }.each do |api, args, method, path|
      request = call(api, args)
      {request.method, request.path}.should eq({method, path})
    end
  end

  it "calls the snapshot, license and other smaller APIs" do
    {
      {"snapshot.create", %({"repository": "r", "snapshot": "s"}), "PUT", "_snapshot/r/s"},
      {"license.get", %({}), "GET", "_license"},
      {"xpack.info", %({}), "GET", "_xpack"},
      {"health_report", %({}), "GET", "_health_report"},
      {"transform.start_transform", %({"transform_id": "t"}), "POST", "_transform/t/_start"},
    }.each do |api, args, method, path|
      request = call(api, args)
      {request.method, request.path}.should eq({method, path})
    end
  end

  it "passes a list of ignored statuses to the client" do
    request = call("indices.delete", %({"index": "i", "ignore": [404, 400]}))
    request.params.should eq({"ignore" => "404,400"})
  end

  it "parses a JSON text body for the smaller APIs" do
    request = call("license.post", {"body" => %({"licenses": []})}.to_json)
    request.body.should eq %({"licenses":[]})
  end

  it "rejects an argument it does not know" do
    expect_raises(Elasticsearch::YamlRunner::Failure, %(unsupported argument "nope")) do
      call("search", %({"nope": 1}))
    end
  end

  it "calls a sample of the security APIs" do
    {
      {"security.put_user", %({"username": "u", "body": {}}), "PUT", "_security/user/u"},
      {"security.put_role", %({"name": "r", "body": "{}"}), "PUT", "_security/role/r"},
      {"security.get_role_mapping", %({"name": ""}), "GET", "_security/role_mapping"},
      {"security.get_service_accounts", %({"namespace": "elastic"}), "GET", "_security/service/elastic"},
      {"security.get_user_profile", %({"uid": "u1"}), "GET", "_security/profile/u1"},
    }.each do |api, args, method, path|
      request = call(api, args)
      {request.method, request.path}.should eq({method, path})
    end
  end

  it "calls a sample of the machine learning APIs" do
    {
      {"ml.put_job", %({"job_id": "j", "body": "{}"}), "PUT", "_ml/anomaly_detectors/j"},
      {"ml.open_job", %({"job_id": "j"}), "POST", "_ml/anomaly_detectors/j/_open"},
      {"ml.post_data", %({"job_id": "j", "body": [{"a": 1}]}), "POST", "_ml/anomaly_detectors/j/_data"},
      {"ml.start_datafeed", %({"datafeed_id": "d", "start": "0"}), "POST", "_ml/datafeeds/d/_start"},
      {"ml.get_trained_models", %({"model_id": "m", "size": 1}), "GET", "_ml/trained_models/m"},
    }.each do |api, args, method, path|
      request = call(api, args)
      {request.method, request.path}.should eq({method, path})
    end
  end

  it "calls the connector APIs" do
    {
      {"connector.put", %({"connector_id": "c", "body": {}}), "PUT", "_connector/c"},
      {"connector.delete", %({"connector_id": "c", "hard": true}), "DELETE", "_connector/c"},
      {"connector.update_name", %({"connector_id": "c", "body": {}}), "PUT", "_connector/c/_name"},
      {"connector.sync_job_get", %({"connector_sync_job_id": "j"}), "GET", "_connector/_sync_job/j"},
      {"connector.sync_job_post", %({"body": {}}), "POST", "_connector/_sync_job"},
    }.each do |api, args, method, path|
      request = call(api, args)
      {request.method, request.path}.should eq({method, path})
    end
  end

  it "calls the watcher and X-Pack usage APIs" do
    {
      {"watcher.put_watch", %({"id": "w", "body": {}}), "PUT", "_watcher/watch/w"},
      {"watcher.deactivate_watch", %({"watch_id": "w"}), "PUT", "_watcher/watch/w/_deactivate"},
      {"watcher.stop", %({}), "POST", "_watcher/_stop"},
      {"xpack.usage", %({}), "GET", "_xpack/usage"},
    }.each do |api, args, method, path|
      request = call(api, args)
      {request.method, request.path}.should eq({method, path})
    end
  end
end
