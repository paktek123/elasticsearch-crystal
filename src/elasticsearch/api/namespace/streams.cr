module Elasticsearch
  module API
    module Streams
      module Actions; end

      # Client for the "streams" namespace (includes the {Streams::Actions} methods).
      # These APIs are experimental and need Elasticsearch 9.1+.
      #
      class StreamsClient < Common::Client
        include Streams::Actions
      end
    end
  end
end
