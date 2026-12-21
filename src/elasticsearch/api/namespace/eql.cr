module Elasticsearch
  module API
    module Eql
      module Actions; end

      # Client for the "eql" namespace (includes the {Eql::Actions} methods)
      #
      class EqlClient < Common::Client
        include Eql::Actions
      end
    end
  end
end
