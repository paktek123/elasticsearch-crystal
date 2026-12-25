module Elasticsearch
  module API
    module SearchApplication
      module Actions; end

      # Client for the "search_application" namespace (includes the {SearchApplication::Actions} methods).
      #
      # See https://www.elastic.co/guide/en/elasticsearch/reference/current/search-application-apis.html
      class SearchApplicationClient < Common::Client
        include SearchApplication::Actions
      end
    end
  end
end
