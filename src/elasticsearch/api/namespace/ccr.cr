module Elasticsearch
  module API
    module CCR
      module Actions; end

      # Client for the "ccr" namespace (includes the {CCR::Actions} methods)
      #
      class CCRClient < Common::Client
        include CCR::Actions
      end
    end
  end
end
