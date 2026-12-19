require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionsMsearchTest
      include Spec

      context "Actions: Msearch: " do
        subject = Elasticsearch::Test.client

        it "should run two queries in one request" do
          subject.indices.create({:index => "test_index"})
          subject.index({:index => "test_index", :type => "_doc", :id => "1", :refresh => "true", :body => {"title" => "foo"}})
          subject.index({:index => "test_index", :type => "_doc", :id => "2", :refresh => "true", :body => {"title" => "bar"}})
          # PUT does not send query params on this branch, so refresh explicitly.
          subject.indices.refresh({:index => "test_index"})
          response = subject.msearch({:index => "test_index", :body => [
            {} of String => String, {"query" => {"match" => {"title" => "foo"}}},
            {} of String => String, {"query" => {"match" => {"title" => "bar"}}},
          ]}).as(JSON::Any)
          response["responses"].as_a.size.should eq(2)
        end
      end
    end
  end
end
