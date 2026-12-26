require "../../spec_helper"

module Elasticsearch
  module Test
    class SynonymSetTest
      include Spec

      context "Synonyms: Synonym set: " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          # The set cannot be deleted while an index analyzer uses it.
          subject.indices.delete({:index => "test-synonyms-index", :ignore => 404})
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

        it "pages through a synonym set with search_after" do
          skip_unless_es(">= 9.5")
          rules = ["a", "b", "c"].map { |id| {"id" => id, "synonyms" => "#{id}1, #{id}2"} }
          subject.synonyms.put_synonym({:id => "test-synonyms", :body => {"synonyms_set" => rules}})

          first = subject.synonyms.get_synonym({:id => "test-synonyms", :size => 1}).as(JSON::Any)
          first["synonyms_set"].as_a.map(&.["id"].as_s).should eq(["a"])

          page = subject.synonyms.get_synonym({:id => "test-synonyms", :size => 1, :search_after => "a"}).as(JSON::Any)
          page["synonyms_set"].as_a.map(&.["id"].as_s).should eq(["b"])
        end

        it "puts, gets and deletes a synonym rule" do
          subject.synonyms.put_synonym({:id => "test-synonyms", :body => {"synonyms_set" => [{"id" => "tv", "synonyms" => "tv, television"}]}})

          created = subject.synonyms.put_synonym_rule({:set_id => "test-synonyms", :rule_id => "pc", :body => {"synonyms" => "pc, computer"}}).as(JSON::Any)
          created["result"].as_s.should eq("created")

          rule = subject.synonyms.get_synonym_rule({:set_id => "test-synonyms", :rule_id => "pc"}).as(JSON::Any)
          rule["synonyms"].as_s.should eq("pc, computer")

          deleted = subject.synonyms.delete_synonym_rule({:set_id => "test-synonyms", :rule_id => "pc"}).as(JSON::Any)
          deleted["result"].as_s.should eq("deleted")
          subject.synonyms.get_synonym({:id => "test-synonyms"}).as(JSON::Any)["count"].as_i.should eq(1)
        end

        it "expands a synonym in an index analyzer that uses the set" do
          subject.synonyms.put_synonym({:id => "test-synonyms", :body => {"synonyms_set" => [{"id" => "tv", "synonyms" => "tv, television"}]}})

          subject.indices.create({:index => "test-synonyms-index", :body => {"settings" => {"analysis" => {
            "filter"   => {"my_synonyms" => {"type" => "synonym_graph", "synonyms_set" => "test-synonyms", "updateable" => true}},
            "analyzer" => {"my_analyzer" => {"type" => "custom", "tokenizer" => "standard", "filter" => ["lowercase", "my_synonyms"]}},
          }}}})
          subject.cluster.health({:index => "test-synonyms-index", :wait_for_status => "yellow"})

          result = subject.indices.analyze({:index => "test-synonyms-index", :body => {"analyzer" => "my_analyzer", "text" => "tv"}}).as(JSON::Any)
          result["tokens"].as_a.map(&.["token"].as_s).should contain("television")
        end
      end
    end
  end
end
