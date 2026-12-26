module Elasticsearch
  module API
    module DanglingIndices
      module Actions; end

      # Client for the "dangling_indices" namespace (includes the {DanglingIndices::Actions} methods)
      #
      class DanglingIndicesClient < Common::Client
        include DanglingIndices::Actions
      end
    end
  end
end
