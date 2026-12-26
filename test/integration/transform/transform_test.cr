require "../../spec_helper"

describe "Transform: definitions" do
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
end
