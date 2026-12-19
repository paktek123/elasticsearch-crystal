module Elasticsearch
  module API
    module Inference
      module Actions; end

      # Client for the "inference" namespace (includes the {Inference::Actions} methods)
      #
      class InferenceClient < Common::Client
        include Inference::Actions
      end
    end
  end
end
