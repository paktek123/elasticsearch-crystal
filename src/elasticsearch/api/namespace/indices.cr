module Elasticsearch
  module API
    module Indices
      module Actions; end

      # Client for the "indices" namespace (includes the {Indices::Actions} methods).
      #
      # See https://www.elastic.co/guide/en/elasticsearch/reference/current/indices.html
      class IndicesClient < Common::Client
        include Indices::Actions
      end
    end
  end
end
