require "../../spec_helper"

module Elasticsearch
  module Test
    class SynonymSetTest
      include Spec

      context "Synonyms: Synonym set: " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.synonyms.delete_synonym({:id => "test-synonyms", :ignore => 404})
        end

        it "puts, gets, lists and deletes a synonym set" do
          subject.synonyms.put_synonym({:id => "test-synonyms", :body => {"synonyms_set" => [{"id" => "tv", "synonyms" => "tv, television"}]}})

          set = subject.synonyms.get_synonym({:id => "test-synonyms"}).as(JSON::Any)
          set["count"].as_i.should eq(1)
          set["synonyms_set"][0]["synonyms"].as_s.should eq("tv, television")

          sets = subject.synonyms.get_synonyms_sets({:size => 100}).as(JSON::Any)
          sets["results"].as_a.map { |s| s["synonyms_set"].as_s }.should contain("test-synonyms")

          deleted = subject.synonyms.delete_synonym({:id => "test-synonyms"}).as(JSON::Any)
          deleted["acknowledged"].as_bool.should be_true
        end
      end
    end
  end
end
