require "../../spec_helper"

describe "Transform" do
  client = Elasticsearch::Test.client
  transform_id = "es_crystal_test_transform"
  source = "es_crystal_transform_source"
  dest = "es_crystal_transform_dest"

  it "previews, puts, gets, updates and deletes a pivot transform" do
    definition = {
      "source" => {"index" => source},
      "dest"   => {"index" => dest},
      "pivot"  => {
        "group_by"     => {"customer" => {"terms" => {"field" => "customer.keyword"}}},
        "aggregations" => {"total" => {"sum" => {"field" => "price"}}},
      },
    }

    begin
      client.index({:index => source, :type => "_doc", :id => "1", :body => {"customer" => "a", "price" => 2}, :refresh => true})

      preview = client.transform.preview_transform({:body => definition}).as(JSON::Any)
      preview["preview"][0]["customer"].as_s.should eq "a"

      client.transform.put_transform({:transform_id => transform_id, :body => definition}).as(JSON::Any)["acknowledged"].as_bool.should be_true
      client.transform.get_transform({:transform_id => transform_id}).as(JSON::Any)["count"].as_i.should eq 1

      updated = client.transform.update_transform({:transform_id => transform_id, :body => {"description" => "totals"}})
      updated.as(JSON::Any)["description"].as_s.should eq "totals"

      client.transform.delete_transform({:transform_id => transform_id}).as(JSON::Any)["acknowledged"].as_bool.should be_true
    ensure
      client.transform.delete_transform({:transform_id => transform_id, :force => true, :ignore => 404})
      client.indices.delete({:index => source, :ignore => 404})
    end
  end

  it "starts a batch transform, waits for it to finish, then stops, resets and deletes it" do
    id = "es_crystal_test_batch_transform"
    definition = {
      "source" => {"index" => source},
      "dest"   => {"index" => dest},
      "pivot"  => {
        "group_by"     => {"customer" => {"terms" => {"field" => "customer.keyword"}}},
        "aggregations" => {"total" => {"sum" => {"field" => "price"}}},
      },
    }

    begin
      client.index({:index => source, :type => "_doc", :id => "1", :body => {"customer" => "a", "price" => 2}})
      client.index({:index => source, :type => "_doc", :id => "2", :body => {"customer" => "a", "price" => 3}, :refresh => true})

      client.transform.put_transform({:transform_id => id, :body => definition})
      client.transform.start_transform({:transform_id => id}).as(JSON::Any)["acknowledged"].as_bool.should be_true

      stats = nil
      deadline = Time.utc + 60.seconds
      loop do
        stats = client.transform.get_transform_stats({:transform_id => id}).as(JSON::Any)["transforms"][0]
        # A batch transform stops by itself once its only checkpoint is done.
        last = stats.dig?("checkpointing", "last", "checkpoint").try(&.as_i)
        break if stats["state"].as_s == "stopped" && last == 1
        raise "Transform did not finish in time: #{stats.to_json}" if Time.utc > deadline
        sleep 500.milliseconds
      end

      client.indices.refresh({:index => dest})
      hits = client.search({:index => dest}).as(JSON::Any)["hits"]["hits"]
      hits.size.should eq 1
      hits[0]["_source"]["total"].as_f.should eq 5.0

      client.transform.stop_transform({:transform_id => id, :wait_for_completion => true}).as(JSON::Any)["acknowledged"].as_bool.should be_true
      client.transform.reset_transform({:transform_id => id}).as(JSON::Any)["acknowledged"].as_bool.should be_true
      client.transform.delete_transform({:transform_id => id}).as(JSON::Any)["acknowledged"].as_bool.should be_true
    ensure
      client.transform.stop_transform({:transform_id => id, :force => true, :wait_for_completion => true, :ignore => 404})
      client.transform.delete_transform({:transform_id => id, :force => true, :ignore => 404})
      client.indices.delete({:index => source, :ignore => 404})
      client.indices.delete({:index => dest, :ignore => 404})
    end
  end
end
