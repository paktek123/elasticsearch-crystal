require "../../spec_helper"

module Elasticsearch
  module Test
    class IndicesIndexTemplateTest
      include Spec

      context "Indices: Composable Index Template: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        template = {"index_patterns" => ["ct-*"],
                    "template"       => {"settings" => {"number_of_shards" => 1}}}

        after_each do
          subject.indices.delete_index_template({:name => "ct_test"})
        rescue
          nil
        end

        it "creates, gets, checks and deletes an index template" do
          subject.indices.put_index_template({:name => "ct_test", :body => template})
          subject.indices.exists_index_template({:name => "ct_test"}).should be_true
          got = JSON.parse(subject.indices.get_index_template({:name => "ct_test"}).to_s)
          got["index_templates"][0]["name"].as_s.should eq "ct_test"
          subject.indices.delete_index_template({:name => "ct_test"})
          subject.indices.exists_index_template({:name => "ct_test"}).should be_false
        end

        it "simulates an index template" do
          subject.indices.put_index_template({:name => "ct_test", :body => template})
          by_index = JSON.parse(subject.indices.simulate_index_template({:name => "ct-1"}).to_s)
          by_index["template"]["settings"]["index"]["number_of_shards"].as_s.should eq "1"
          by_name = JSON.parse(subject.indices.simulate_template({:name => "ct_test"}).to_s)
          by_name["template"].should_not be_nil
        end
      end
    end
  end
end
