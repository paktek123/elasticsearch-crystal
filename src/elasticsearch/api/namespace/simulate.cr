module Elasticsearch
  module API
    module Simulate
      module Actions; end

      # Client for the "simulate" namespace (includes the {Simulate::Actions} methods).
      #
      # See https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ingest
      class SimulateClient < Common::Client
        include Simulate::Actions
      end
    end
  end
end
