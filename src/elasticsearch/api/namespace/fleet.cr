module Elasticsearch
  module API
    module Fleet
      module Actions; end

      # Client for the "fleet" namespace (includes the {Fleet::Actions} methods).
      #
      # See https://github.com/elastic/elasticsearch-specification/tree/main/specification/fleet
      class FleetClient < Common::Client
        include Fleet::Actions
      end
    end
  end
end
