module Elasticsearch
  module API
    module Enrich
      module Actions; end

      # Client for the "enrich" namespace (includes the {Enrich::Actions} methods).
      #
      # See https://www.elastic.co/guide/en/elasticsearch/reference/current/enrich-apis.html
      class EnrichClient < Common::Client
        include Enrich::Actions
      end
    end
  end
end
