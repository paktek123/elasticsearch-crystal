require "html"
require "json"

require "./dsl"
require "./api/namespace/common"
require "./api/utils"
require "./esql"
require "./helpers/bulk"
require "./helpers/dense_vector"
require "./helpers/esql"
require "./helpers/msearch"
require "./helpers/reindex"
require "./helpers/search"
require "./helpers/server_sent_events"
require "./helpers/vector_store"

require "./api/actions/**"
require "./types/*"
require "./api/namespace/**"

# Crystal client for Elasticsearch.
#
# ```
# require "elasticsearch-crystal/elasticsearch/api"
#
# client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200})
# client.cat.indices({:format => "json"}).as(JSON::Any)
# ```
#
# See https://www.elastic.co/guide/en/elasticsearch/reference/current/rest-apis.html
module Elasticsearch
  # Elasticsearch REST API bindings.
  module API
    # Client for the Elasticsearch REST API.
    #
    # Index-level actions are available directly on the client, while the
    # `autoscaling`, `cat`, `ccr`, `cluster`, `connector`, `dangling_indices`, `encryption`, `enrich`, `fleet`, `graph`, `indices`, `ingest`, `logstash`, `nodes`, `prometheus`, `query_rules`, `rollup` (deprecated), `search_application`, `shutdown`, `searchable_snapshots`, `simulate`, `slm`, `snapshot`, `streams`, `ssl`, `synonyms`, `tasks`, `text_structure` and `transform`
    # namespaces are exposed as methods returning namespace clients.
    #
    # ```
    # client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200})
    #
    # client.indices.create({:index => "test_index"})
    # client.cat.indices({:format => "json"}).as(JSON::Any)
    # ```
    class Client < Elasticsearch::API::Common::Client
      include Elasticsearch::API::Common
      include Elasticsearch::API::Actions
      include Elasticsearch::API::Autoscaling
      include Elasticsearch::API::CCR
      include Elasticsearch::API::Cluster
      include Elasticsearch::API::Connector
      include Elasticsearch::API::DanglingIndices
      include Elasticsearch::API::Nodes
      include Elasticsearch::API::Prometheus
      include Elasticsearch::API::Indices
      include Elasticsearch::API::Encryption
      include Elasticsearch::API::Enrich
      include Elasticsearch::API::Eql
      include Elasticsearch::API::Fleet
      include Elasticsearch::API::Ingest
      include Elasticsearch::API::Logstash
      include Elasticsearch::API::QueryRules
      include Elasticsearch::API::Rollup
      include Elasticsearch::API::Security
      include Elasticsearch::API::Shutdown
      include Elasticsearch::API::Simulate
      include Elasticsearch::API::SLM
      include Elasticsearch::API::Snapshot
      include Elasticsearch::API::Streams
      include Elasticsearch::API::Ssl
      include Elasticsearch::API::Synonyms
      include Elasticsearch::API::ILM
      include Elasticsearch::API::Tasks
      include Elasticsearch::API::Transform
      include Elasticsearch::API::Cat
      include Elasticsearch::API::License
      include Elasticsearch::API::Xpack
      include Elasticsearch::API::AsyncSearch
      include Elasticsearch::API::SQL
      include Elasticsearch::API::Migration
      include Elasticsearch::API::Features
      include Elasticsearch::API::Esql
      include Elasticsearch::API::ML
      include Elasticsearch::API::Watcher
      include Elasticsearch::API::SearchApplication
      include Elasticsearch::API::Graph
      include Elasticsearch::API::TextStructure
      include Elasticsearch::API::SearchableSnapshots

      # Read-only copy of the settings with credentials redacted. The client reads
      # its settings once at construction, so changing them afterwards has no effect.
      def settings
        Elasticsearch::API::Auth.redact(@settings)
      end

      # Namespace clients are built eagerly so that a single client can be
      # shared across fibers/threads (e.g. Fiber::ExecutionContext::Parallel)
      # without racing on lazy memoization.
      def initialize(settings : Hash(Symbol, _))
        super(settings)
        @async_search = Elasticsearch::API::AsyncSearch::AsyncSearchClient.new @settings
        @autoscaling = Elasticsearch::API::Autoscaling::AutoscalingClient.new @settings
        @cat = Elasticsearch::API::Cat::CatClient.new @settings
        @ccr = Elasticsearch::API::CCR::CCRClient.new @settings
        @cluster = Elasticsearch::API::Cluster::ClusterClient.new @settings
        @connector = Elasticsearch::API::Connector::ConnectorClient.new @settings
        @dangling_indices = Elasticsearch::API::DanglingIndices::DanglingIndicesClient.new @settings
        @encryption = Elasticsearch::API::Encryption::EncryptionClient.new @settings
        @enrich = Elasticsearch::API::Enrich::EnrichClient.new @settings
        @eql = Elasticsearch::API::Eql::EqlClient.new @settings
        @esql = Elasticsearch::API::Esql::EsqlClient.new @settings
        @features = Elasticsearch::API::Features::FeaturesClient.new @settings
        @fleet = Elasticsearch::API::Fleet::FleetClient.new @settings
        @graph = Elasticsearch::API::Graph::GraphClient.new @settings
        @ilm = Elasticsearch::API::ILM::ILMClient.new @settings
        @indices = Elasticsearch::API::Indices::IndicesClient.new @settings
        @inference = Elasticsearch::API::Inference::InferenceClient.new @settings
        @ingest = Elasticsearch::API::Ingest::IngestClient.new @settings
        @license = Elasticsearch::API::License::LicenseClient.new @settings
        @logstash = Elasticsearch::API::Logstash::LogstashClient.new @settings
        @migration = Elasticsearch::API::Migration::MigrationClient.new @settings
        @ml = Elasticsearch::API::ML::MLClient.new @settings
        @nodes = Elasticsearch::API::Nodes::NodesClient.new @settings
        @prometheus = Elasticsearch::API::Prometheus::PrometheusClient.new @settings
        @search_application = Elasticsearch::API::SearchApplication::SearchApplicationClient.new @settings
        @searchable_snapshots = Elasticsearch::API::SearchableSnapshots::SearchableSnapshotsClient.new @settings
        @query_rules = Elasticsearch::API::QueryRules::QueryRulesClient.new @settings
        @rollup = Elasticsearch::API::Rollup::RollupClient.new @settings
        @security = Elasticsearch::API::Security::SecurityClient.new @settings
        @shutdown = Elasticsearch::API::Shutdown::ShutdownClient.new @settings
        @simulate = Elasticsearch::API::Simulate::SimulateClient.new @settings
        @slm = Elasticsearch::API::SLM::SLMClient.new @settings
        @snapshot = Elasticsearch::API::Snapshot::SnapshotClient.new @settings
        @sql = Elasticsearch::API::SQL::SQLClient.new @settings
        @streams = Elasticsearch::API::Streams::StreamsClient.new @settings
        @ssl = Elasticsearch::API::Ssl::SslClient.new @settings
        @synonyms = Elasticsearch::API::Synonyms::SynonymsClient.new @settings
        @tasks = Elasticsearch::API::Tasks::TasksClient.new @settings
        @text_structure = Elasticsearch::API::TextStructure::TextStructureClient.new @settings
        @transform = Elasticsearch::API::Transform::TransformClient.new @settings
        @watcher = Elasticsearch::API::Watcher::WatcherClient.new @settings
        @xpack = Elasticsearch::API::Xpack::XpackClient.new @settings
      end

      # Rebuilds the namespace clients from the current settings; used by `with_options`,
      # so that a child client's namespaces carry the child's settings.
      protected def reset_namespaces : Nil
        @async_search = Elasticsearch::API::AsyncSearch::AsyncSearchClient.new @settings
        @autoscaling = Elasticsearch::API::Autoscaling::AutoscalingClient.new @settings
        @cat = Elasticsearch::API::Cat::CatClient.new @settings
        @ccr = Elasticsearch::API::CCR::CCRClient.new @settings
        @cluster = Elasticsearch::API::Cluster::ClusterClient.new @settings
        @connector = Elasticsearch::API::Connector::ConnectorClient.new @settings
        @dangling_indices = Elasticsearch::API::DanglingIndices::DanglingIndicesClient.new @settings
        @encryption = Elasticsearch::API::Encryption::EncryptionClient.new @settings
        @enrich = Elasticsearch::API::Enrich::EnrichClient.new @settings
        @eql = Elasticsearch::API::Eql::EqlClient.new @settings
        @esql = Elasticsearch::API::Esql::EsqlClient.new @settings
        @features = Elasticsearch::API::Features::FeaturesClient.new @settings
        @fleet = Elasticsearch::API::Fleet::FleetClient.new @settings
        @graph = Elasticsearch::API::Graph::GraphClient.new @settings
        @ilm = Elasticsearch::API::ILM::ILMClient.new @settings
        @indices = Elasticsearch::API::Indices::IndicesClient.new @settings
        @inference = Elasticsearch::API::Inference::InferenceClient.new @settings
        @ingest = Elasticsearch::API::Ingest::IngestClient.new @settings
        @license = Elasticsearch::API::License::LicenseClient.new @settings
        @logstash = Elasticsearch::API::Logstash::LogstashClient.new @settings
        @migration = Elasticsearch::API::Migration::MigrationClient.new @settings
        @ml = Elasticsearch::API::ML::MLClient.new @settings
        @nodes = Elasticsearch::API::Nodes::NodesClient.new @settings
        @prometheus = Elasticsearch::API::Prometheus::PrometheusClient.new @settings
        @search_application = Elasticsearch::API::SearchApplication::SearchApplicationClient.new @settings
        @searchable_snapshots = Elasticsearch::API::SearchableSnapshots::SearchableSnapshotsClient.new @settings
        @query_rules = Elasticsearch::API::QueryRules::QueryRulesClient.new @settings
        @rollup = Elasticsearch::API::Rollup::RollupClient.new @settings
        @security = Elasticsearch::API::Security::SecurityClient.new @settings
        @shutdown = Elasticsearch::API::Shutdown::ShutdownClient.new @settings
        @simulate = Elasticsearch::API::Simulate::SimulateClient.new @settings
        @slm = Elasticsearch::API::SLM::SLMClient.new @settings
        @snapshot = Elasticsearch::API::Snapshot::SnapshotClient.new @settings
        @sql = Elasticsearch::API::SQL::SQLClient.new @settings
        @streams = Elasticsearch::API::Streams::StreamsClient.new @settings
        @ssl = Elasticsearch::API::Ssl::SslClient.new @settings
        @synonyms = Elasticsearch::API::Synonyms::SynonymsClient.new @settings
        @tasks = Elasticsearch::API::Tasks::TasksClient.new @settings
        @text_structure = Elasticsearch::API::TextStructure::TextStructureClient.new @settings
        @transform = Elasticsearch::API::Transform::TransformClient.new @settings
        @watcher = Elasticsearch::API::Watcher::WatcherClient.new @settings
        @xpack = Elasticsearch::API::Xpack::XpackClient.new @settings
      end

      # The serializer class
      #
      def serializer
        @settings[:serializer] || Elasticsearch::API::Common::Constants::DEFAULT_SERIALIZER
      end

      # Closes the pooled connections of this client and its namespace clients.
      def close : Nil
        super
        {@async_search, @autoscaling, @cat, @ccr, @cluster, @connector, @dangling_indices, @encryption, @enrich, @eql, @esql, @features, @fleet, @graph, @ilm, @indices, @inference, @ingest, @license, @logstash, @migration, @ml, @nodes, @prometheus, @query_rules, @rollup, @search_application, @searchable_snapshots, @security, @shutdown, @simulate, @slm, @snapshot, @sql, @streams, @ssl, @synonyms, @tasks, @text_structure, @transform, @watcher, @xpack}.each &.close_pool
      end

      def async_search
        @async_search
      end

      def autoscaling
        @autoscaling
      end

      def cat
        @cat
      end

      def ccr
        @ccr
      end

      def cluster
        @cluster
      end

      def connector
        @connector
      end

      def dangling_indices
        @dangling_indices
      end

      def encryption
        @encryption
      end

      def enrich
        @enrich
      end

      def eql
        @eql
      end

      def esql
        @esql
      end

      def features
        @features
      end

      def fleet
        @fleet
      end

      def graph
        @graph
      end

      def ilm
        @ilm
      end

      def indices
        @indices
      end

      def inference
        @inference
      end

      def ingest
        @ingest
      end

      def license
        @license
      end

      def logstash
        @logstash
      end

      def migration
        @migration
      end

      def ml
        @ml
      end

      def nodes
        @nodes
      end

      def prometheus
        @prometheus
      end

      def search_application
        @search_application
      end

      def searchable_snapshots
        @searchable_snapshots
      end

      def query_rules
        @query_rules
      end

      def rollup
        @rollup
      end

      def security
        @security
      end

      def shutdown
        @shutdown
      end

      def simulate
        @simulate
      end

      def slm
        @slm
      end

      def snapshot
        @snapshot
      end

      def sql
        @sql
      end

      def streams
        @streams
      end

      def ssl
        @ssl
      end

      def synonyms
        @synonyms
      end

      def tasks
        @tasks
      end

      def text_structure
        @text_structure
      end

      def transform
        @transform
      end

      def watcher
        @watcher
      end

      def xpack
        @xpack
      end
    end
  end
end
