require "../../spec_helper"

module Elasticsearch
  module Test
    class InferenceTest
      include Spec

      context "Inference: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        # Requires an ES 8.x/9.x cluster with ML; get/delete round-trip only.
        it "Lists inference endpoints" do
          subject.inference.get
        end

        # 4xx responses raise; :ignore => 404 returns the error body instead.
        it "Returns 404 for a missing endpoint" do
          result = subject.inference.get({:task_type => "sparse_embedding", :inference_id => "does-not-exist", :ignore => 404}).as(JSON::Any)
          result["status"].as_i.should eq 404
          result["error"]["type"].as_s.should eq "resource_not_found_exception"
          result = subject.inference.delete({:task_type => "sparse_embedding", :inference_id => "does-not-exist", :dry_run => true, :ignore => 404}).as(JSON::Any)
          result["status"].as_i.should eq 404
        end

        it "Gets the preconfigured ELSER endpoint" do
          result = subject.inference.get({:inference_id => ".elser-2-elasticsearch"}).as(JSON::Any)
          # Skip when the cluster has no ML / no preconfigured endpoint.
          if result["status"]?.try(&.as_i?) != 404
            result["endpoints"][0]["inference_id"].as_s.should eq ".elser-2-elasticsearch"
          end
        end

        if Elasticsearch::Test.es_version_at_least?(subject, 9, 4)
          # A successful call needs an external embedding service, so only the route is checked.
          it "Returns 404 for embedding on a missing endpoint" do
            result = subject.inference.embedding({:inference_id => "does-not-exist", :body => {"input" => "x"}, :ignore => 404}).as(JSON::Any)
            result["status"].as_i.should eq 404
            result["error"]["type"].as_s.should eq "resource_not_found_exception"
          end
        end

        # A successful call needs an external model service, so only the routes are checked.
        if Elasticsearch::Test.es_version_at_least?(subject, 9, 6)
          it "Returns 404 for the 9.6 inference APIs on a missing endpoint" do
            # Actions delete keys from the hash they are given, so each call gets its own.
            args = -> { {:inference_id => "does-not-exist", :body => {"input" => "x"}, :ignore => 404} }
            chat = {:inference_id => "does-not-exist", :body => {"messages" => [{"role" => "user", "content" => "x"}]}, :ignore => 404}
            # The server parses the body before looking up the endpoint, so it must be valid.
            document = {"type" => "pdf", "format" => "base64", "value" => "data:application/pdf;base64,JVBERi0="}
            extraction = {:inference_id => "does-not-exist", :body => {"input" => {"content" => document}}, :ignore => 404}
            # Chat completion reports errors in its own shape, with no top-level "status".
            error = subject.inference.chat_completion(chat).as(JSON::Any)["error"]
            error["code"].as_s.should eq "not_found"
            error["type"].as_s.should eq "resource_not_found_exception"
            [
              subject.inference.decision(args.call),
              subject.inference.document_extraction(extraction),
            ].each do |response|
              result = response.as(JSON::Any)
              result["status"].as_i.should eq 404
              result["error"]["type"].as_s.should eq "resource_not_found_exception"
            end
          end
        end

        # The region policy APIs only exist on ES 9.5+. Read-only: with no policy
        # configured, which is the default, the server answers 404.
        if Elasticsearch::Test.es_version?(">= 9.5")
          it "Gets the region policy" do
            result = subject.inference.get_region_policy({:ignore => 404}).as(JSON::Any)
            if result["status"]?
              result["status"].as_i.should eq 404
              result["error"]["type"].as_s.should eq "resource_not_found_exception"
            else
              result["region_policy"]?.should_not be_nil
            end
          end
        else
          pending "Gets the region policy (needs Elasticsearch 9.5+)" { }
        end

        # A real service endpoint needs provider credentials, so send empty settings and only
        # check that the route exists (an unknown route has a String `error`).
        it "Rejects a service endpoint without settings" do
          body = {"service" => "openai", "service_settings" => {} of String => String}
          result = subject.inference.put_openai({:task_type => "text_embedding", :inference_id => "crystal-put-openai", :body => body, :ignore => [400, 403]}).as(JSON::Any)
          result["error"]["type"].as_s.should_not be_empty
        end

        it "Requires inference_id" do
          expect_raises(ArgumentError) { subject.inference.put({:timeout => "1s", :body => {"service" => "elser"}}) }
          expect_raises(ArgumentError) { subject.inference.rerank({:timeout => "1s", :body => {"input" => "a"}}) }
        end
      end
    end
  end
end
