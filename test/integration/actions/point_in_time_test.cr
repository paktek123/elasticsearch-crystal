require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionsPointInTimeTest
      include Spec

      context "Actions: Point in time: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        Spec.after_each do
          subject.indices.delete({:index => "test_pit_index", :ignore => 404})
        end

        it "opens a PIT, paginates with search_after and closes the PIT" do
          subject.indices.create({:index => "test_pit_index"})
          [1, 2, 3].each do |i|
            subject.create({:index => "test_pit_index",
                            :type  => "_doc",
                            :id    => i.to_s,
                            :body  => {"title" => "Test #{i}", "n" => i}})
          end
          subject.indices.refresh({:index => "test_pit_index"})

          pit = subject.open_point_in_time({:index => "test_pit_index", :keep_alive => "1m"}).as(JSON::Any)
          pit_id = pit["id"].as_s
          current_pit_id = pit_id

          begin
            # First page: no index in the request, the PIT identifies the indices
            page1 = subject.search({:body => {
              "size"  => 2,
              "query" => {"match_all" => {} of String => String},
              "pit"   => {"id" => pit_id, "keep_alive" => "1m"},
              "sort"  => [{"n" => "asc"}, {"_shard_doc" => "asc"}],
            }}).as(JSON::Any)
            hits1 = page1["hits"]["hits"].as_a
            hits1.size.should eq(2)

            # Second page: continue from the sort values of the last hit
            page2 = subject.search({:body => {
              "size"         => 2,
              "query"        => {"match_all" => {} of String => String},
              "pit"          => {"id" => page1["pit_id"].as_s, "keep_alive" => "1m"},
              "sort"         => [{"n" => "asc"}, {"_shard_doc" => "asc"}],
              "search_after" => hits1.last["sort"],
            }}).as(JSON::Any)
            page2["hits"]["hits"].as_a.size.should eq(1)

            current_pit_id = page2["pit_id"].as_s
          ensure
            # Close the PIT even if an assertion above failed
            subject.close_point_in_time({:body => {"id" => current_pit_id}})
          end
        end
      end
    end
  end
end
