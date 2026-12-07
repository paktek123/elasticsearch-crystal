module Elasticsearch
  module API
    module Cluster
      module Actions; end

      # Client for the "cluster" namespace (includes the {Cluster::Actions} methods).
      #
      # See https://www.elastic.co/guide/en/elasticsearch/reference/current/cluster.html
      class ClusterClient < Common::Client
        include Cluster::Actions
      end
    end
  end
end
