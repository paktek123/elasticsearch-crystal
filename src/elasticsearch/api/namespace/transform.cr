module Elasticsearch
  module API
    module Transform
      module Actions; end

      # Client for the "transform" namespace (includes the {Transform::Actions} methods)
      #
      class TransformClient < Common::Client
        include Transform::Actions
      end
    end
  end
end
