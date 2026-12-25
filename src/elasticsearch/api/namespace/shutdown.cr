module Elasticsearch
  module API
    module Shutdown
      module Actions; end

      # Client for the "shutdown" namespace (includes the {Shutdown::Actions} methods).
      #
      # See https://www.elastic.co/guide/en/elasticsearch/reference/current/node-lifecycle-api.html
      class ShutdownClient < Common::Client
        include Shutdown::Actions
      end
    end
  end
end
