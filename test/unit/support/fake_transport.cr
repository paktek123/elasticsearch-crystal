require "../../../src/elasticsearch/api"
require "spec"
require "json"

# A fake transport for unit specs: no cluster, no network.
#
# Every `perform_request` call is recorded and a canned `Response` is returned.
module Elasticsearch
  module Test
    record RecordedRequest,
      method : String,
      path : String,
      params : Hash(String, String),
      body : String?,
      headers : Hash(String, String)? = nil,
      retry : Bool = true

    # Shared by the root client and its namespace clients so that a call such as
    # `client.indices.create` ends up in the same list as `client.search`.
    class Recorder
      getter requests = [] of RecordedRequest
      property response : Elasticsearch::API::Common::Response
      # Answers for the next requests, used before `response`; an Exception is raised.
      getter queued = [] of Elasticsearch::API::Common::Response | Exception

      def initialize
        @response = Recorder.default_response
      end

      def self.default_response
        Elasticsearch::API::Common::Response.new(200, "{}", HTTP::Headers.new)
      end

      def last
        requests.last
      end

      def respond_with(status : Int32 = 200, body : String = "{}", headers : HTTP::Headers = HTTP::Headers.new)
        @response = Elasticsearch::API::Common::Response.new(status, body, headers)
      end

      # NDJSON String bodies are sent as-is, everything else is JSON encoded, like the real transport.
      private def serialized_body(body, headers)
        return nil if body.nil?
        if body.is_a?(String) && headers && headers["Content-Type"]? == "application/x-ndjson"
          body
        else
          body.to_json
        end
      end

      # Mirrors how the real transport turns arguments into a query string and body.
      def record(method, path, params, body, headers = nil, ndjson = false, retry = true)
        normalized = {} of String => String
        params.each do |k, v|
          next if k.to_s == "body"      # the real transport sends :body as the request body only
          next if k.to_s == "opaque_id" # sent as a header, never in the query string
          value = Elasticsearch::API::Common::Client.query_value(k.to_s, v)
          normalized[k.to_s] = value.is_a?(Array) ? v.to_s : value
        end
        @requests << RecordedRequest.new(method.to_s, path.to_s, normalized, body.nil? ? nil : (ndjson ? body.to_s : serialized_body(body, headers)), headers, retry)
        answer = @queued.shift? || @response
        raise answer if answer.is_a?(Exception)
        answer
      end
    end

    module FakeTransport
      getter recorder : Recorder = Recorder.new

      def perform_request(method, path, params = {} of String => String, body = {} of String => String | Nil, headers : Hash(String, String)? = nil, opaque_id : String? = nil, *, ndjson : Bool = false, endpoint : String? = nil, caller_path : String = __FILE__, retry : Bool = true)
        recorder.record(method, path, params, body, headers, ndjson, retry)
      end
    end

    class FakeAsyncSearchClient < Elasticsearch::API::AsyncSearch::AsyncSearchClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeAutoscalingClient < Elasticsearch::API::Autoscaling::AutoscalingClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeCatClient < Elasticsearch::API::Cat::CatClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeClusterClient < Elasticsearch::API::Cluster::ClusterClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeConnectorClient < Elasticsearch::API::Connector::ConnectorClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeDanglingIndicesClient < Elasticsearch::API::DanglingIndices::DanglingIndicesClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeEsqlClient < Elasticsearch::API::Esql::EsqlClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeEncryptionClient < Elasticsearch::API::Encryption::EncryptionClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeEnrichClient < Elasticsearch::API::Enrich::EnrichClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeEqlClient < Elasticsearch::API::Eql::EqlClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeCCRClient < Elasticsearch::API::CCR::CCRClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeILMClient < Elasticsearch::API::ILM::ILMClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeIndicesClient < Elasticsearch::API::Indices::IndicesClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeIngestClient < Elasticsearch::API::Ingest::IngestClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeMigrationClient < Elasticsearch::API::Migration::MigrationClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeMLClient < Elasticsearch::API::ML::MLClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeFeaturesClient < Elasticsearch::API::Features::FeaturesClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeSearchApplicationClient < Elasticsearch::API::SearchApplication::SearchApplicationClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeSearchableSnapshotsClient < Elasticsearch::API::SearchableSnapshots::SearchableSnapshotsClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeQueryRulesClient < Elasticsearch::API::QueryRules::QueryRulesClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeRollupClient < Elasticsearch::API::Rollup::RollupClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeSecurityClient < Elasticsearch::API::Security::SecurityClient
      include FakeTransport

      def initialize(@settings, @recorder : Recorder)
      end
    end

    class FakeSQLClient < Elasticsearch::API::SQL::SQLClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeInferenceClient < Elasticsearch::API::Inference::InferenceClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeLicenseClient < Elasticsearch::API::License::LicenseClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeXpackClient < Elasticsearch::API::Xpack::XpackClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeNodesClient < Elasticsearch::API::Nodes::NodesClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakePrometheusClient < Elasticsearch::API::Prometheus::PrometheusClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeShutdownClient < Elasticsearch::API::Shutdown::ShutdownClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeSimulateClient < Elasticsearch::API::Simulate::SimulateClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeSLMClient < Elasticsearch::API::SLM::SLMClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeSnapshotClient < Elasticsearch::API::Snapshot::SnapshotClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeStreamsClient < Elasticsearch::API::Streams::StreamsClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeSynonymsClient < Elasticsearch::API::Synonyms::SynonymsClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeTasksClient < Elasticsearch::API::Tasks::TasksClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeTransformClient < Elasticsearch::API::Transform::TransformClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeWatcherClient < Elasticsearch::API::Watcher::WatcherClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeFleetClient < Elasticsearch::API::Fleet::FleetClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeLogstashClient < Elasticsearch::API::Logstash::LogstashClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeGraphClient < Elasticsearch::API::Graph::GraphClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeSslClient < Elasticsearch::API::Ssl::SslClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeTextStructureClient < Elasticsearch::API::TextStructure::TextStructureClient
      include FakeTransport

      def initialize(@settings, @recorder)
      end
    end

    class FakeClient < Elasticsearch::API::Client
      include FakeTransport

      def initialize(@settings = Elasticsearch::API::Common::Settings{:host => "localhost", :port => 9200})
      end

      def async_search
        @fake_async_search ||= FakeAsyncSearchClient.new(@settings, recorder)
      end

      def autoscaling
        @fake_autoscaling ||= FakeAutoscalingClient.new(@settings, recorder)
      end

      def cat
        @fake_cat ||= FakeCatClient.new(@settings, recorder)
      end

      def ccr
        @fake_ccr ||= FakeCCRClient.new(@settings, recorder)
      end

      def cluster
        @fake_cluster ||= FakeClusterClient.new(@settings, recorder)
      end

      def connector
        @fake_connector ||= FakeConnectorClient.new(@settings, recorder)
      end

      def dangling_indices
        @fake_dangling_indices ||= FakeDanglingIndicesClient.new(@settings, recorder)
      end

      def encryption
        @fake_encryption ||= FakeEncryptionClient.new(@settings, recorder)
      end

      def enrich
        @fake_enrich ||= FakeEnrichClient.new(@settings, recorder)
      end

      def eql
        @fake_eql ||= FakeEqlClient.new(@settings, recorder)
      end

      def esql
        @fake_esql ||= FakeEsqlClient.new(@settings, recorder)
      end

      def fleet
        @fake_fleet ||= FakeFleetClient.new(@settings, recorder)
      end

      def graph
        @fake_graph ||= FakeGraphClient.new(@settings, recorder)
      end

      def ingest
        @fake_ingest ||= FakeIngestClient.new(@settings, recorder)
      end

      def ilm
        @fake_ilm ||= FakeILMClient.new(@settings, recorder)
      end

      def indices
        @fake_indices ||= FakeIndicesClient.new(@settings, recorder)
      end

      def search_application
        @fake_search_application ||= FakeSearchApplicationClient.new(@settings, recorder)
      end

      def searchable_snapshots
        @fake_searchable_snapshots ||= FakeSearchableSnapshotsClient.new(@settings, recorder)
      end

      def query_rules
        @fake_query_rules ||= FakeQueryRulesClient.new(@settings, recorder)
      end

      def rollup
        @fake_rollup ||= FakeRollupClient.new(@settings, recorder)
      end

      def security
        @fake_security ||= FakeSecurityClient.new(@settings, recorder)
      end

      def sql
        @fake_sql ||= FakeSQLClient.new(@settings, recorder)
      end

      def logstash
        @fake_logstash ||= FakeLogstashClient.new(@settings, recorder)
      end

      def migration
        @fake_migration ||= FakeMigrationClient.new(@settings, recorder)
      end

      def ml
        @fake_ml ||= FakeMLClient.new(@settings, recorder)
      end

      def features
        @fake_features ||= FakeFeaturesClient.new(@settings, recorder)
      end

      def inference
        @fake_inference ||= FakeInferenceClient.new(@settings, recorder)
      end

      def license
        @fake_license ||= FakeLicenseClient.new(@settings, recorder)
      end

      def xpack
        @fake_xpack ||= FakeXpackClient.new(@settings, recorder)
      end

      def nodes
        @fake_nodes ||= FakeNodesClient.new(@settings, recorder)
      end

      def prometheus
        @fake_prometheus ||= FakePrometheusClient.new(@settings, recorder)
      end

      def shutdown
        @fake_shutdown ||= FakeShutdownClient.new(@settings, recorder)
      end

      def simulate
        @fake_simulate ||= FakeSimulateClient.new(@settings, recorder)
      end

      def slm
        @fake_slm ||= FakeSLMClient.new(@settings, recorder)
      end

      def snapshot
        @fake_snapshot ||= FakeSnapshotClient.new(@settings, recorder)
      end

      def streams
        @fake_streams ||= FakeStreamsClient.new(@settings, recorder)
      end

      def ssl
        @fake_ssl ||= FakeSslClient.new(@settings, recorder)
      end

      def synonyms
        @fake_synonyms ||= FakeSynonymsClient.new(@settings, recorder)
      end

      def tasks
        @fake_tasks ||= FakeTasksClient.new(@settings, recorder)
      end

      def text_structure
        @fake_text_structure ||= FakeTextStructureClient.new(@settings, recorder)
      end

      def transform
        @fake_transform ||= FakeTransformClient.new(@settings, recorder)
      end

      def watcher
        @fake_watcher ||= FakeWatcherClient.new(@settings, recorder)
      end
    end
  end
end
