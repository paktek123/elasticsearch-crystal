require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionsMsearchTemplateTest
      include Spec

      context "Actions: Msearch Template: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        Spec.after_each do
          subject.indices.delete({:index => "test_index"})
        end

        it "should run two inline templates in one request" do
          subject.indices.create({:index => "test_index"})
          subject.index({:index => "test_index", :type => "_doc", :id => "1", :refresh => "true", :body => {"title" => "foo"}})
          subject.index({:index => "test_index", :type => "_doc", :id => "2", :refresh => "true", :body => {"title" => "bar"}})
          response = subject.msearch_template({:index => "test_index", :body => [
            {} of String => String, {"source" => {"query" => {"match" => {"title" => "{{q}}"}}}, "params" => {"q" => "foo"}},
            {} of String => String, {"source" => {"query" => {"match" => {"title" => "{{q}}"}}}, "params" => {"q" => "bar"}},
          ]}).as(JSON::Any)
          response["responses"].as_a.size.should eq(2)
        end
      end
    end
  end
end
