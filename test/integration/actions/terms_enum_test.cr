require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionsTermsEnumTest
      include Spec

      context "Actions: Terms Enum: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        it "requires an index and a body" do
          expect_raises(ArgumentError) { subject.terms_enum({:index => "test_terms_enum"}) }
          expect_raises(ArgumentError) { subject.terms_enum({:body => {"field" => "tags"}}) }
        end

        # terms_enum requires Elasticsearch 7.14+; the example is pending on older nodes
        if Elasticsearch::Test.es_version_at_least?(subject, 7, 14)
          it "enumerates terms matching a prefix" do
            begin
              subject.indices.create({:index => "test_terms_enum", :body => {"mappings" => {"properties" => {"tags" => {"type" => "keyword"}}}}})
              subject.index({:index => "test_terms_enum", :type => "_doc", :id => "1", :body => {"tags" => "kibana"}})
              subject.indices.refresh({:index => "test_terms_enum"})
              response = subject.terms_enum({:index => "test_terms_enum", :body => {"field" => "tags", "string" => "ki"}}).as(JSON::Any)
              response["terms"].as_a.map(&.as_s).should contain("kibana")
            ensure
              subject.indices.delete({:index => "test_terms_enum"})
            end
          end
        else
          pending "enumerates terms matching a prefix (needs Elasticsearch 7.14+)" { }
        end
      end
    end
  end
end
