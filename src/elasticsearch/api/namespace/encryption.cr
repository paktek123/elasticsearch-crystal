module Elasticsearch
  module API
    module Encryption
      module Actions; end

      # Client for the "encryption" namespace (includes the {Encryption::Actions} methods).
      #
      # Experimental, Elasticsearch 9.5+.
      class EncryptionClient < Common::Client
        include Encryption::Actions
      end
    end
  end
end
