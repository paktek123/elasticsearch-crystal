module Elasticsearch
  module API
    module Features
      module Actions; end

      # Client for the "features" namespace (includes the {Features::Actions} methods)
      #
      class FeaturesClient < Common::Client
        include Features::Actions
      end
    end
  end
end
