module Elasticsearch
  module API
    module Ingest
      module Actions; end

      # Client for the "ingest" namespace (includes the {Ingest::Actions} methods).
      #
      # See https://www.elastic.co/guide/en/elasticsearch/reference/current/ingest-apis.html
      class IngestClient < Common::Client
        include Ingest::Actions
      end
    end
  end
end
