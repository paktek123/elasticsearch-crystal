require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionsCompressionTest
      include Spec

      context "Actions: Compression: " do
        subject = Elasticsearch::Test::Client.new(Elasticsearch::Test.settings.merge({:compression => true}))

        it "sends gzip bulk and search bodies and reads the responses" do
          subject.indices.create({:index => "compression_test"})

          response = subject.bulk({:index => "compression_test", :refresh => "true", :body => [
            {"index" => {"_id" => "1"}},
            {"title" => "foo"},
          ]}).as(JSON::Any)
          response["errors"].as_bool.should eq(false)

          response = subject.search({:index => "compression_test", :body => {"query" => {"match" => {"title" => "foo"}}}}).as(JSON::Any)
          response["hits"]["total"]["value"].as_i.should eq(1)

          subject.indices.delete({:index => "compression_test"})
        end
      end
    end
  end
end
