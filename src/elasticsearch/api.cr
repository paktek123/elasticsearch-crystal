require "html"
require "json"

require "./api/namespace/common"
require "./api/utils"
require "./helpers/bulk"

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
    # `cat`, `cluster`, `indices`, `ingest`, `nodes`, `snapshot` and `tasks`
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
      include Elasticsearch::API::Cluster
      include Elasticsearch::API::Nodes
      include Elasticsearch::API::Indices
      include Elasticsearch::API::Eql
      include Elasticsearch::API::Ingest
      include Elasticsearch::API::Security
      include Elasticsearch::API::Snapshot
      include Elasticsearch::API::ILM
      include Elasticsearch::API::Tasks
      include Elasticsearch::API::Cat
      include Elasticsearch::API::License
      include Elasticsearch::API::Xpack
      include Elasticsearch::API::AsyncSearch
      include Elasticsearch::API::SQL
      include Elasticsearch::API::Migration
      include Elasticsearch::API::Features
      include Elasticsearch::API::Esql

      # Read-only copy of the settings with credentials redacted. The client reads
      # its settings once at construction, so changing them afterwards has no effect.
      def settings
        Elasticsearch::API::Auth.redact(@settings)
      end

      protected def reset_namespaces : Nil
        @async_search = nil
        @cat = nil
        @cluster = nil
        @eql = nil
        @esql = nil
        @features = nil
        @ilm = nil
        @indices = nil
        @inference = nil
        @ingest = nil
        @license = nil
        @migration = nil
        @nodes = nil
        @security = nil
        @snapshot = nil
        @sql = nil
        @tasks = nil
        @xpack = nil
      end

      # The serializer class
      #
      def serializer
        @settings[:serializer] || Elasticsearch::API::Common::Constants::DEFAULT_SERIALIZER
      end

      def async_search
        @async_search ||= Elasticsearch::API::AsyncSearch::AsyncSearchClient.new @settings
      end

      # Closes the pooled connections of this client and its namespace clients.
      def close : Nil
        super
        {@async_search, @cat, @cluster, @indices, @ingest, @nodes, @snapshot, @tasks}.each &.try(&.close)
      end

      def cat
        @cat ||= Elasticsearch::API::Cat::CatClient.new @settings
      end

      def cluster
        @cluster ||= Elasticsearch::API::Cluster::ClusterClient.new @settings
      end

      def eql
        @eql ||= Elasticsearch::API::Eql::EqlClient.new @settings
      end

      def esql
        @esql ||= Elasticsearch::API::Esql::EsqlClient.new @settings
      end

      def ilm
        @ilm ||= Elasticsearch::API::ILM::ILMClient.new @settings
      end

      def indices
        @indices ||= Elasticsearch::API::Indices::IndicesClient.new @settings
      end

      def ingest
        @ingest ||= Elasticsearch::API::Ingest::IngestClient.new @settings
      end

      def features
        @features ||= Elasticsearch::API::Features::FeaturesClient.new @settings
      end

      def migration
        @migration ||= Elasticsearch::API::Migration::MigrationClient.new @settings
      end

      def inference
        @inference ||= Elasticsearch::API::Inference::InferenceClient.new @settings
      end

      def license
        @license ||= Elasticsearch::API::License::LicenseClient.new @settings
      end

      def nodes
        @nodes ||= Elasticsearch::API::Nodes::NodesClient.new @settings
      end

      def security
        @security ||= Elasticsearch::API::Security::SecurityClient.new @settings
      end

      def snapshot
        @snapshot ||= Elasticsearch::API::Snapshot::SnapshotClient.new @settings
      end

      def xpack
        @xpack ||= Elasticsearch::API::Xpack::XpackClient.new @settings
      end

      def sql
        @sql ||= Elasticsearch::API::SQL::SQLClient.new @settings
      end

      def tasks
        @tasks ||= Elasticsearch::API::Tasks::TasksClient.new @settings
      end
    end
  end
end
