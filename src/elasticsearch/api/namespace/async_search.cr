module Elasticsearch
  module API
    module AsyncSearch
      module Actions; end

      # Client for the "async_search" namespace (includes the {AsyncSearch::Actions} methods)
      #
      class AsyncSearchClient < Common::Client
        include AsyncSearch::Actions
      end
    end
  end
end
