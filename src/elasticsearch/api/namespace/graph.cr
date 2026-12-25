module Elasticsearch
  module API
    module Graph
      module Actions; end

      # Client for the "graph" namespace (includes the {Graph::Actions} methods)
      #
      class GraphClient < Common::Client
        include Graph::Actions
      end
    end
  end
end
