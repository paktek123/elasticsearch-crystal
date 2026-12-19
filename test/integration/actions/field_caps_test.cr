require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionsFieldCapsTest
      include Spec

      context "Actions: Field Caps: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        Spec.after_each do
          subject.indices.delete({:index => "test_field_caps", :ignore => 404})
        end

        it "gets field capabilities" do
          subject.indices.create({:index => "test_field_caps"})
          response = subject.field_caps({:index => "test_field_caps", :fields => "*"}).as(JSON::Any)
          response["fields"]?.should_not be_nil
        end

        it "gets field capabilities with an index filter body" do
          subject.indices.create({:index => "test_field_caps"})
          response = subject.field_caps({:index => "test_field_caps", :fields => "*",
                                         :body => {"index_filter" => {"match_all" => {} of String => String}}}).as(JSON::Any)
          response["fields"]?.should_not be_nil
        end
      end
    end
  end
end
