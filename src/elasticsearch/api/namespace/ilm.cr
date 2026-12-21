module Elasticsearch
  module API
    module ILM
      module Actions; end

      # Client for the "ilm" namespace (includes the {ILM::Actions} methods)
      #
      class ILMClient < Common::Client
        include ILM::Actions
      end
    end
  end
end
