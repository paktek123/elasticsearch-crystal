require "html"
require "json"

require "./api/namespace/common"
require "./api/utils"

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
      include Elasticsearch::API::Ingest
      include Elasticsearch::API::Snapshot
      include Elasticsearch::API::Tasks
      include Elasticsearch::API::Cat

      # Settings are deep-copied on construction. The getter returns a deep copy (nested
      # hashes such as `:headers` included), so changing it cannot affect (or race with)
      # a client that is shared across fibers/threads.
      def settings : Elasticsearch::API::Common::Settings
        @settings.clone
      end

      # Namespace clients are built eagerly so that a single client can be
      # shared across fibers/threads (e.g. Fiber::ExecutionContext::Parallel)
      # without racing on lazy memoization.
      def initialize(settings : Hash)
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
