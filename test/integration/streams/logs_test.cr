require "../../spec_helper"

module Elasticsearch
  module Test
    class StreamsLogsTest
      include Spec

      context "Streams: logs: " do
        subject = Elasticsearch::Test.client

        it "enables, reports and disables a logs stream" do
          skip_unless_es(">= 9.1")
          name = Elasticsearch::Test.es_version?(">= 9.4") ? "logs.otel" : "logs"

          begin
            before = subject.streams.status.as(JSON::Any)
          rescue ex : Elasticsearch::BadRequestError
            raise ex if Elasticsearch::Test.es_version?(">= 9.2")
            pending!("9.1 releases serve the streams APIs only with the logs_stream feature flag")
          end
          was_enabled = before[name]["enabled"].as_bool

          begin
            enabled = subject.streams.logs_enable({:name => name, :timeout => "30s"}).as(JSON::Any)
            enabled["acknowledged"].as_bool.should be_true
            subject.streams.status.as(JSON::Any)[name]["enabled"].as_bool.should be_true

            disabled = subject.streams.logs_disable({:name => name, :timeout => "30s"}).as(JSON::Any)
            disabled["acknowledged"].as_bool.should be_true
            subject.streams.status.as(JSON::Any)[name]["enabled"].as_bool.should be_false
          ensure
            # The setting is cluster state that the suite's wipe does not reset.
            if was_enabled
              subject.streams.logs_enable({:name => name})
            else
              subject.streams.logs_disable({:name => name})
            end
          end
        end
      end
    end
  end
end
