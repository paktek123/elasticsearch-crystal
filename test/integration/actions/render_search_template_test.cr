require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionsRenderSearchTemplateTest
      include Spec

      context "Actions: Render Search Template: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        Spec.after_each do
          subject.indices.delete({:index => "test_index"})
        end

        it "should render a stored mustache template" do
          subject.put_script({:id => "test_template", :body => {"script" => {
            "lang"   => "mustache",
            "source" => {"query" => {"match" => {"title" => "{{q}}"}}},
          }}})
          response = subject.render_search_template({:id => "test_template", :body => {
            "params" => {"q" => "foo"},
          }}).as(JSON::Any)
          response["template_output"]["query"]["match"]["title"].as_s.should eq("foo")
          subject.delete_script({:id => "test_template"})
        end

        it "should render an inline template" do
          response = subject.render_search_template({:body => {
            "source" => {"query" => {"match" => {"title" => "{{q}}"}}},
            "params" => {"q" => "bar"},
          }}).as(JSON::Any)
          response["template_output"]["query"]["match"]["title"].as_s.should eq("bar")
        end
      end
    end
  end
end
