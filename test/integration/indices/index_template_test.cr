require "../../spec_helper"

module Elasticsearch
  module Test
    class IndicesIndexTemplateTest
      include Spec

      context "Indices: Composable Index Template: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        template = {"index_patterns" => ["ct-*"],
                    "template"       => {"settings" => {"number_of_shards" => 1}}}

        it "creates, gets, checks and deletes an index template" do
          subject.indices.put_index_template({:name => "ct_test", :body => template})
          subject.indices.exists_index_template({:name => "ct_test"}).should be_true
          subject.indices.get_index_template({:name => "ct_test"})
          subject.indices.delete_index_template({:name => "ct_test"})
          subject.indices.exists_index_template({:name => "ct_test"}).should be_false
        end

        it "simulates an index template" do
          subject.indices.put_index_template({:name => "ct_test", :body => template})
          subject.indices.simulate_index_template({:name => "ct-1"})
          subject.indices.simulate_template({:name => "ct_test"})
          subject.indices.delete_index_template({:name => "ct_test"})
        end
      end
    end
  end
end
