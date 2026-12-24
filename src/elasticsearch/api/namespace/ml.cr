module Elasticsearch
  module API
    module ML
      module Actions; end

      # Client for the "ml" (machine learning) namespace (includes the {ML::Actions} methods).
      #
      # See https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
      class MLClient < Common::Client
        include ML::Actions
      end
    end
  end
end
