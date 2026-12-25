module Elasticsearch
  module API
    module TextStructure
      module Actions; end

      # Client for the "text_structure" namespace (includes the {TextStructure::Actions} methods)
      #
      class TextStructureClient < Common::Client
        include TextStructure::Actions
      end
    end
  end
end
