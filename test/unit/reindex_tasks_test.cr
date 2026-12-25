require "../spec_helper_base"

module Elasticsearch
  module Test
    # Client with a stubbed perform_request that records the request
    class StubClient < Elasticsearch::API::Client
      property last_method : String = ""
      property last_path : String = ""
      property last_params = {} of String => String

      def initialize(settings : Hash)
        super(settings)
      end

      def perform_request(method, path, params = {} of String => String, body = {} of String => String | Nil, *, endpoint : String? = nil)
        @last_method = method
        @last_path = path
        @last_params = {} of String => String
        params.each { |k, v| @last_params[k.to_s] = v.to_s }
        Elasticsearch::API::Common::Response.new 200, "{}", HTTP::Headers.new
      end
    end

    class ReindexTasksUnitTest
      include Spec

      context "Unit: reindex task APIs: " do
        subject = Elasticsearch::Test::StubClient.new({:host => "localhost", :port => 9250})

        it "get_reindex builds GET /_reindex/{task_id}" do
          subject.get_reindex({:task_id => "node1:42", :wait_for_completion => "true", :timeout => "10s"})
          subject.last_method.should eq("GET")
          subject.last_path.should eq("_reindex/node1%3A42")
          subject.last_params.should eq({"wait_for_completion" => "true", "timeout" => "10s"})
        end

        it "rejects a blank or dot task_id instead of calling another endpoint" do
          ["", "  ", ".", ".."].each do |bad|
            expect_raises(ArgumentError) { subject.get_reindex({:task_id => bad}) }
            expect_raises(ArgumentError) { subject.cancel_reindex({:task_id => bad}) }
          end
          expect_raises(ArgumentError) { subject.get_reindex }
          expect_raises(ArgumentError) { subject.cancel_reindex }
        end

        it "get_reindex URL-escapes task_id" do
          subject.get_reindex({:task_id => "a/b c"})
          subject.last_path.should eq("_reindex/a%2Fb%20c")
        end

        it "get_reindex requires task_id" do
          expect_raises(ArgumentError) { subject.get_reindex }
        end

        it "get_reindex rejects unsupported params" do
          expect_raises(ArgumentError) { subject.get_reindex({:task_id => "n:1", :detailed => "true"}) }
        end

        it "list_reindex builds GET /_reindex" do
          subject.list_reindex({:detailed => "true"})
          subject.last_method.should eq("GET")
          subject.last_path.should eq("_reindex")
          subject.last_params.should eq({"detailed" => "true"})
        end

        it "list_reindex works without arguments" do
          subject.list_reindex
          subject.last_path.should eq("_reindex")
          subject.last_params.should be_empty
        end

        it "cancel_reindex builds POST /_reindex/{task_id}/_cancel" do
          subject.cancel_reindex({:task_id => "node1:42", :wait_for_completion => "false"})
          subject.last_method.should eq("POST")
          subject.last_path.should eq("_reindex/node1%3A42/_cancel")
          subject.last_params.should eq({"wait_for_completion" => "false"})
        end

        it "cancel_reindex URL-escapes task_id" do
          subject.cancel_reindex({:task_id => "a/b"})
          subject.last_path.should eq("_reindex/a%2Fb/_cancel")
        end

        it "cancel_reindex requires task_id" do
          expect_raises(ArgumentError) { subject.cancel_reindex }
        end
      end
    end
  end
end
