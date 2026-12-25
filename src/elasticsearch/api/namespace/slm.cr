module Elasticsearch
  module API
    module SLM
      module Actions; end

      # Client for the "slm" namespace (includes the {SLM::Actions} methods)
      #
      class SLMClient < Common::Client
        include SLM::Actions
      end
    end
  end
end
