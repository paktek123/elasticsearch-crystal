require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionsSearchTemplateTest
      include Spec

      context "Actions: Search Template: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        Spec.after_each do
          subject.indices.delete({:index => "test_index"})
          subject.delete_script({:id => "test_template"})
        end

        it "should execute an inline template" do
          subject.indices.create({:index => "test_index"})
          subject.index({:index => "test_index", :type => "_doc", :id => "1", :body => {"title" => "foo"}})
          subject.index({:index => "test_index", :type => "_doc", :id => "2", :body => {"title" => "bar"}})
          # PUT does not send query params on this branch, so refresh explicitly.
          subject.indices.refresh({:index => "test_index"})
          response = subject.search_template({:index => "test_index", :body => {
            "source" => {"query" => {"match" => {"title" => "{{q}}"}}},
            "params" => {"q" => "foo"},
          }}).as(JSON::Any)
          response["hits"]["hits"].as_a.size.should eq(1)
        end

        it "should execute a stored mustache template" do
          subject.indices.create({:index => "test_index"})
          subject.index({:index => "test_index", :type => "_doc", :id => "1", :body => {"title" => "foo"}})
          subject.index({:index => "test_index", :type => "_doc", :id => "2", :body => {"title" => "bar"}})
          # PUT does not send query params on this branch, so refresh explicitly.
          subject.indices.refresh({:index => "test_index"})
          subject.put_script({:id => "test_template", :body => {"script" => {
            "lang"   => "mustache",
            "source" => {"query" => {"match" => {"title" => "{{q}}"}}},
          }}})
          response = subject.search_template({:index => "test_index", :body => {
            "id"     => "test_template",
            "params" => {"q" => "bar"},
          }}).as(JSON::Any)
          response["hits"]["hits"].as_a.size.should eq(1)
        end
      end
    end
  end
end
