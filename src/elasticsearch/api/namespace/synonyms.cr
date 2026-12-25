module Elasticsearch
  module API
    module Synonyms
      module Actions; end

      # Client for the "synonyms" namespace (includes the {Synonyms::Actions} methods).
      #
      # See https://www.elastic.co/guide/en/elasticsearch/reference/current/synonyms-apis.html
      class SynonymsClient < Common::Client
        include Synonyms::Actions
      end
    end
  end
end
