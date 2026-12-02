require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionsTermsEnumTest
      include Spec

      context "Actions: Terms Enum: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        Spec.after_each do
          subject.indices.delete({:index => "test_terms_enum"})
        end

        # terms_enum requires Elasticsearch 7.14+
        it "enumerates terms matching a prefix" do
          subject.indices.create({:index => "test_terms_enum", :body => {"mappings" => {"properties" => {"tags" => {"type" => "keyword"}}}}})
          subject.index({:index => "test_terms_enum", :id => "1", :refresh => true, :body => {"tags" => "kibana"}})
          subject.terms_enum({:index => "test_terms_enum", :body => {"field" => "tags", "string" => "ki"}})
        end

        it "requires a body" do
          expect_raises(ArgumentError) { subject.terms_enum({:index => "test_terms_enum"}) }
        end
      end
    end
  end
end
