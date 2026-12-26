module Elasticsearch
  module API
    module Rollup
      module Actions; end

      # Client for the "rollup" namespace (includes the {Rollup::Actions} methods).
      #
      # Deprecated since Elasticsearch 8.11: rollups are replaced by downsampling.
      #
      # See https://www.elastic.co/guide/en/elasticsearch/reference/current/rollup-apis.html
      class RollupClient < Common::Client
        include Rollup::Actions
      end
    end
  end
end
