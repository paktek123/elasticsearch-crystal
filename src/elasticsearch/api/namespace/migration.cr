module Elasticsearch
  module API
    module Migration
      module Actions; end

      # Client for the "migration" namespace (includes the {Migration::Actions} methods)
      #
      class MigrationClient < Common::Client
        include Migration::Actions
      end
    end
  end
end
