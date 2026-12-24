require "../../spec_helper"

module Elasticsearch
  module Test
    class ClusterComponentTemplateTest
      include Spec

      context "Cluster: Component Template: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        # wipe_cluster does not remove component templates. The index template goes
        # first: a component template cannot be deleted while it is in use.
        after_each do
          subject.indices.delete_index_template({:name => "component_it", :ignore => 404})
          subject.cluster.delete_component_template({:name => "component_it_settings", :ignore => 404})
        end

        it "creates, checks, gets, composes and deletes a component template" do
          component = {"template" => {"settings" => {"number_of_shards" => 1}}}
          subject.cluster.put_component_template({:name => "component_it_settings", :body => component})
          subject.cluster.exists_component_template({:name => "component_it_settings"}).should be_true
          got = subject.cluster.get_component_template({:name => "component_it_settings"}).as(JSON::Any)
          got["component_templates"][0]["name"].as_s.should eq "component_it_settings"

          subject.indices.put_index_template({:name => "component_it",
                                              :body => {"index_patterns" => ["component-it-*"],
                                                        "composed_of" => ["component_it_settings"]}})
          simulated = subject.indices.simulate_index_template({:name => "component-it-1"}).as(JSON::Any)
          simulated["template"]["settings"]["index"]["number_of_shards"].as_s.should eq "1"

          subject.indices.delete_index_template({:name => "component_it"})
          subject.cluster.delete_component_template({:name => "component_it_settings"})
          subject.cluster.exists_component_template({:name => "component_it_settings"}).should be_false
        end
      end
    end
  end
end
