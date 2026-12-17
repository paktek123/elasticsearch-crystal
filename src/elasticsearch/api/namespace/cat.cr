module Elasticsearch
  module API
    module Cat
      module Actions; end

      # Client for the "cat" namespace (includes the {Cat::Actions} methods).
      #
      # See https://www.elastic.co/guide/en/elasticsearch/reference/current/cat.html
      class CatClient < Common::Client
        include Cat::Actions
      end
    end
  end
end
