require "../../spec_helper"

# Connector APIs work with a basic license, so this runs on the default CI cluster.
# Connectors live in a hidden index that wipe_cluster keeps: clean them up here.
describe "Connector" do
  client = Elasticsearch::Test.client
  id = "es-crystal-connector"
  index = "es-crystal-connector-index"
  created = [] of String

  after_each do
    unless created.empty?
      # 8.x always deletes permanently and rejects `hard`
      soft_delete = Elasticsearch::Test.es_version?(">= 9.0")
      created.each do |c|
        if soft_delete
          client.connector.delete({:connector_id => c, :hard => true, :ignore => 404})
        else
          client.connector.delete({:connector_id => c, :ignore => 404})
        end
      end
      created.clear
    end
  end

  # The first write creates hidden indices and aliases that the wipe keeps, and that
  # other specs would see in `cat.indices` and `cat.aliases`.
  after_all do
    client.indices.delete({:index => ".elastic-connectors-v1", :ignore => 404})
    client.indices.delete({:index => ".elastic-connectors-sync-jobs-v1", :ignore => 404})
  end

  it "creates, gets, lists, checks in, updates and deletes a connector" do
    skip_unless_es(">= 8.12")
    created << id
    response = client.connector.put({:connector_id => id, :body => {
      "index_name" => index, "name" => "es-crystal", "service_type" => "google_drive",
    }}).as(JSON::Any)
    response["id"].as_s.should eq id

    response = client.connector.get({:connector_id => id}).as(JSON::Any)
    response["index_name"].as_s.should eq index

    response = client.connector.list({
      :index_name => [index], :connector_name => "es-crystal", :service_type => "google_drive",
      :query => "es-crystal*", :from => 0, :size => 10,
    }).as(JSON::Any)
    response["results"].as_a.map(&.["id"].as_s).should eq [id]

    response = client.connector.check_in({:connector_id => id}).as(JSON::Any)
    response["result"].as_s.should eq "updated"

    client.connector.last_sync({:connector_id => id, :body => {
      "last_sync_status" => "completed", "last_indexed_document_count" => 3,
    }})
    response = client.connector.get({:connector_id => id}).as(JSON::Any)
    response["last_seen"].as_s?.should_not be_nil
    response["last_sync_status"].as_s.should eq "completed"
    response["last_indexed_document_count"].as_i.should eq 3

    response = client.connector.delete({:connector_id => id, :delete_sync_jobs => true}).as(JSON::Any)
    response["acknowledged"].as_bool.should be_true

    expect_raises(Elasticsearch::NotFoundError) { client.connector.get({:connector_id => id}) }
    if Elasticsearch::Test.es_version?(">= 9.0")
      response = client.connector.get({:connector_id => id, :include_deleted => true}).as(JSON::Any)
      response["deleted"].as_bool.should be_true
      response = client.connector.list({:include_deleted => true}).as(JSON::Any)
      response["results"].as_a.map(&.["id"].as_s).should contain id
    end
  end

  it "updates the name, index name and scheduling of a connector" do
    skip_unless_es(">= 8.13")
    created << id
    client.connector.put({:connector_id => id, :body => {"index_name" => index, "name" => "es-crystal"}})

    client.connector.update_name({:connector_id => id, :body => {"name" => "renamed", "description" => "updated"}})
    client.connector.update_index_name({:connector_id => id, :body => {"index_name" => "#{index}-renamed"}})
    schedule = {"enabled" => true, "interval" => "0 0 0 * * ?"}
    client.connector.update_scheduling({:connector_id => id, :body => {"scheduling" => {"full" => schedule}}})

    response = client.connector.get({:connector_id => id}).as(JSON::Any)
    response["name"].as_s.should eq "renamed"
    response["description"].as_s.should eq "updated"
    response["index_name"].as_s.should eq "#{index}-renamed"
    response["scheduling"]["full"]["enabled"].as_bool.should be_true
    response["scheduling"]["full"]["interval"].as_s.should eq "0 0 0 * * ?"

    response = client.connector.delete({:connector_id => id}).as(JSON::Any)
    response["acknowledged"].as_bool.should be_true
  end

  it "posts, gets, lists, updates, cancels and deletes sync jobs" do
    skip_unless_es(">= 8.12")
    created << id
    client.connector.put({:connector_id => id, :body => {"index_name" => index, "service_type" => "google_drive"}})

    post = {:body => {"id" => id, "job_type" => "full", "trigger_method" => "on_demand"}}
    job = client.connector.sync_job_post(post).as(JSON::Any)["id"].as_s
    job_arguments = {:connector_sync_job_id => job}

    response = client.connector.sync_job_get(job_arguments).as(JSON::Any)
    response["status"].as_s.should eq "pending"
    response["connector"]["id"].as_s.should eq id

    response = client.connector.sync_job_list({
      :connector_id => id, :status => "pending", :job_type => ["full", "incremental"], :from => 0, :size => 10,
    }).as(JSON::Any)
    response["results"].as_a.map(&.["id"].as_s).should eq [job]

    response = client.connector.sync_job_check_in(job_arguments).as(JSON::Any)
    response["result"].as_s.should eq "updated"

    client.connector.sync_job_update_stats({:connector_sync_job_id => job, :body => {
      "deleted_document_count" => 1, "indexed_document_count" => 2,
      "indexed_document_volume" => 3, "total_document_count" => 4,
    }})
    response = client.connector.sync_job_get(job_arguments).as(JSON::Any)
    response["indexed_document_count"].as_i.should eq 2
    response["total_document_count"].as_i.should eq 4

    client.connector.sync_job_cancel(job_arguments)
    response = client.connector.sync_job_get(job_arguments).as(JSON::Any)
    response["status"].as_s.should eq "canceled"

    response = client.connector.sync_job_delete(job_arguments).as(JSON::Any)
    response["acknowledged"].as_bool.should be_true
    expect_raises(Elasticsearch::NotFoundError) { client.connector.sync_job_get(job_arguments) }
  end

  it "claims a sync job and sets its error" do
    skip_unless_es(">= 8.15")
    created << id
    client.connector.put({:connector_id => id, :body => {"index_name" => index, "service_type" => "google_drive"}})
    job = client.connector.sync_job_post({:body => {"id" => id}}).as(JSON::Any)["id"].as_s

    client.connector.sync_job_claim({:connector_sync_job_id => job, :body => {"worker_hostname" => "es-crystal"}})
    response = client.connector.sync_job_get({:connector_sync_job_id => job}).as(JSON::Any)
    response["status"].as_s.should eq "in_progress"
    response["worker_hostname"].as_s.should eq "es-crystal"

    client.connector.sync_job_error({:connector_sync_job_id => job, :body => {"error" => "boom"}})
    response = client.connector.sync_job_get({:connector_sync_job_id => job}).as(JSON::Any)
    response["status"].as_s.should eq "error"
    response["error"].as_s.should eq "boom"
  end

  it "creates connectors with generated ids" do
    skip_unless_es(">= 8.12")
    posted = client.connector.post.as(JSON::Any)["id"].as_s
    created << posted
    put = client.connector.put({:body => {"name" => "es-crystal-generated"}}).as(JSON::Any)["id"].as_s
    created << put
    put.should_not eq posted

    response = client.connector.list.as(JSON::Any)
    ids = response["results"].as_a.map(&.["id"].as_s)
    ids.should contain posted
    ids.should contain put
  end
end
