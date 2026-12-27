require "../../spec_helper"

module Elasticsearch
  module Test
    class AsyncSearchTest
      include Spec

      context "AsyncSearch: " do
        subject = Elasticsearch::Test.client

        it "submits, polls status, gets results and deletes" do
          subject.indices.create({:index => "async_search_test"})
          subject.index({:index => "async_search_test", :type => "_doc", :id => "1", :body => {"title" => "test"}})
          subject.indices.refresh({:index => "async_search_test"})

          submitted = (subject.async_search.submit({
            :index                       => "async_search_test",
            :body                        => {"query" => {"match_all" => {} of String => String}},
            :wait_for_completion_timeout => "0s",
            :keep_on_completion          => true,
          }).as(JSON::Any))
          id = submitted["id"].as_s

          running = true
          50.times do
            status = subject.async_search.status({:id => id}).as(JSON::Any)
            running = status["is_running"].as_bool
            break unless running
            sleep 100.milliseconds
          end
          running.should be_false

          results = subject.async_search.get({:id => id}).as(JSON::Any)
          results["is_running"].as_bool.should be_false
          results["response"]["hits"]["total"]["value"].as_i.should eq(1)

          subject.async_search.delete({:id => id})
        end

        it "gets results with return_intermediate_results" do
          skip_unless_es(">= 9.4")
          subject.indices.create({:index => "async_search_test"})

          submitted = subject.async_search.submit({
            :index                       => "async_search_test",
            :body                        => {"query" => {"match_all" => {} of String => String}},
            :wait_for_completion_timeout => "0s",
            :keep_on_completion          => true,
          }).as(JSON::Any)
          id = submitted["id"].as_s

          results = subject.async_search.get({:id => id, :return_intermediate_results => true}).as(JSON::Any)
          results["id"].as_s.should eq id

          subject.async_search.delete({:id => id})
        end

        it "raises when id is missing" do
          expect_raises(ArgumentError) { subject.async_search.get }
          expect_raises(ArgumentError) { subject.async_search.status }
          expect_raises(ArgumentError) { subject.async_search.delete }
        end
      end
    end
  end
end
