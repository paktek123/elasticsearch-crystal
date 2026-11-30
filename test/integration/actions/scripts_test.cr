require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionsScriptsTest
      include Spec

      context "Actions: Stored Scripts: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        Spec.after_each do
          subject.indices.delete({:index => "test_index"})
        end

        it "should put, get and delete a stored script" do
          subject.put_script({:id => "test_script", :body => {"script" => {
            "lang"   => "mustache",
            "source" => {"query" => {"match_all" => {} of String => String}},
          }}})
          response = subject.get_script({:id => "test_script"}).as(JSON::Any)
          response["found"].as_bool.should be_true
          subject.delete_script({:id => "test_script"})
        end
      end
    end
  end
end
