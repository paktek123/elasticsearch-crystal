require "html"
require "json"

require "./api/namespace/common"
require "./api/utils"

require "./api/actions/**"
require "./api/namespace/**"

module Elasticsearch
  module API
    class Client < Elasticsearch::API::Common::Client
      
      include Elasticsearch::API::Common
      include Elasticsearch::API::Actions
      include Elasticsearch::API::Cluster
      include Elasticsearch::API::Nodes
      include Elasticsearch::API::Indices
      include Elasticsearch::API::Ingest
      include Elasticsearch::API::Snapshot
      include Elasticsearch::API::Tasks
      include Elasticsearch::API::Cat

      # Settings are copied on construction and never mutated afterwards.
      getter :settings

      # Namespace clients are built eagerly so that a single client can be
      # shared across fibers/threads (e.g. Fiber::ExecutionContext::Parallel)
      # without racing on lazy memoization.
      def initialize(settings : Hash(Symbol, String | Int32))
        super(settings)
        @cat = Elasticsearch::API::Cat::CatClient.new @settings
        @cluster = Elasticsearch::API::Cluster::ClusterClient.new @settings
        @indices = Elasticsearch::API::Indices::IndicesClient.new @settings
        @ingest = Elasticsearch::API::Ingest::IngestClient.new @settings
        @nodes = Elasticsearch::API::Nodes::NodesClient.new @settings
        @snapshot = Elasticsearch::API::Snapshot::SnapshotClient.new @settings
        @tasks = Elasticsearch::API::Tasks::TasksClient.new @settings
      end

      # The serializer class
      #
      def serializer
        @settings[:serializer] || Elasticsearch::API::Common::Constants::DEFAULT_SERIALIZER
      end

      def cat
        @cat
      end

      def cluster
        @cluster
      end

      def indices
        @indices
      end

      def ingest
        @ingest
      end

      def nodes
        @nodes
      end

      def snapshot
        @snapshot
      end

      def tasks
        @tasks
      end
    end
  end
end
